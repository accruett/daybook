require "rails_helper"

RSpec.describe "OAuth authorizations", type: :request do
  let(:user) { create(:user) }
  let(:client) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end
  let(:code_verifier) { "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk" }
  let(:authorize_params) do
    { client_id: client.uid, redirect_uri: client.redirect_uri, response_type: "code",
      code_challenge: "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
      code_challenge_method: "S256", state: "xyz" }
  end

  def redirect_params
    Rack::Utils.parse_query(URI(response.location).query)
  end

  def exchange_code(code, verifier: code_verifier)
    post oauth_token_path, params: {
      grant_type: "authorization_code", code:, code_verifier: verifier,
      client_id: client.uid, redirect_uri: client.redirect_uri
    }
  end

  it "sends guests to sign in, then back to the authorization" do
    get oauth_authorization_path(authorize_params)

    expect(response).to redirect_to(new_session_path)

    sign_in(user)

    expect(response).to redirect_to(oauth_authorization_url(authorize_params))
  end

  it "names a no-email user by their username on the consent page" do
    no_email_user = create(:user, :no_email)
    sign_in(no_email_user)

    get oauth_authorization_path(authorize_params)

    expect(response.body).to include(no_email_user.username)
  end

  context "when signed in" do
    before { sign_in(user) }

    it "asks for consent, leading with the redirect host, then the client's name and the user" do
      get oauth_authorization_path(authorize_params)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Connect claude.ai", "calling itself “Claude”",
        user.email_address, "See your trackers and entries, and add, change or delete entries")
    end

    it "links the privacy policy beside the choice" do
      get oauth_authorization_path(authorize_params)

      assert_select ".auth-card a[href=?]", privacy_path, text: "Privacy policy"
    end

    it "escapes a client name that carries HTML" do
      client.update!(name: "<b>Claude</b>")

      get oauth_authorization_path(authorize_params)

      expect(response.body).to include("&lt;b&gt;Claude&lt;/b&gt;")
      expect(response.body).not_to include("<b>Claude</b>")
    end

    it "redirects back with a code that exchanges for tokens with the right verifier" do
      post oauth_authorization_path, params: authorize_params

      expect(response.location).to start_with("https://claude.ai/api/mcp/auth_callback?")
      expect(redirect_params["state"]).to eq("xyz")

      exchange_code(redirect_params["code"])

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("token_type" => "Bearer", "expires_in" => 3600,
        "scope" => "mcp")
      expect(response.parsed_body).to include("access_token", "refresh_token")
      expect(OauthAccessToken.last.resource_owner_id).to eq(user.id)
    end

    it "refuses the code with the wrong verifier" do
      post oauth_authorization_path, params: authorize_params

      exchange_code(redirect_params["code"], verifier: "wrong" * 10)

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body["error"]).to eq("invalid_grant")
    end

    it "refuses a code used twice" do
      post oauth_authorization_path, params: authorize_params
      code = redirect_params["code"]
      exchange_code(code)

      exchange_code(code)

      expect(response.parsed_body["error"]).to eq("invalid_grant")
    end

    it "swaps a refresh token for a new pair" do
      post oauth_authorization_path, params: authorize_params
      exchange_code(redirect_params["code"])
      first = response.parsed_body

      post oauth_token_path, params: { grant_type: "refresh_token",
        refresh_token: first["refresh_token"], client_id: client.uid }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["access_token"]).not_to eq(first["access_token"])
      expect(response.parsed_body["refresh_token"]).not_to eq(first["refresh_token"])
    end

    it "keeps the connection date across refreshes" do
      post oauth_authorization_path, params: authorize_params
      exchange_code(redirect_params["code"])
      OauthAccessToken.last.update!(connected_at: 10.days.ago)

      post oauth_token_path, params: { grant_type: "refresh_token",
        refresh_token: response.parsed_body["refresh_token"], client_id: client.uid }

      expect(OauthAccessToken.last.connected_at).to be_within(1.second).of(10.days.ago)
    end

    it "refuses a refresh once the connection is past 90 days, asking to sign in again" do
      post oauth_authorization_path, params: authorize_params
      exchange_code(redirect_params["code"])
      OauthAccessToken.last.update!(connected_at: 91.days.ago)

      expect {
        post oauth_token_path, params: { grant_type: "refresh_token",
          refresh_token: response.parsed_body["refresh_token"], client_id: client.uid }
      }.not_to change(OauthAccessToken, :count)

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body).to eq("error" => "invalid_grant", "error_description" =>
        "This connection to Daybook expired after 90 days. Sign in again to reconnect.")
    end

    it "ends the earlier connection when the user connects the same client again" do
      post oauth_authorization_path, params: authorize_params
      exchange_code(redirect_params["code"])
      earlier = response.parsed_body

      post oauth_authorization_path, params: authorize_params
      exchange_code(redirect_params["code"])
      post oauth_token_path, params: { grant_type: "refresh_token",
        refresh_token: earlier["refresh_token"], client_id: client.uid }

      expect(response.parsed_body["error"]).to eq("invalid_grant")
      expect(OauthAccessToken.where(revoked_at: nil).count).to eq(1)
    end

    it "redirects back with access_denied when the user denies" do
      delete oauth_authorization_path, params: authorize_params

      expect(response.location).to start_with("https://claude.ai/api/mcp/auth_callback?")
      expect(redirect_params).to include("error" => "access_denied", "state" => "xyz")
    end

    it "refuses an authorization without a PKCE challenge" do
      get oauth_authorization_path(authorize_params.except(:code_challenge, :code_challenge_method))

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("Can&#39;t connect")
    end

    it "refuses the plain PKCE method" do
      get oauth_authorization_path(authorize_params.merge(code_challenge_method: "plain"))

      expect(response).to have_http_status(:bad_request)
    end

    it "refuses a redirect URI the client didn't register, without redirecting" do
      get oauth_authorization_path(authorize_params.merge(redirect_uri: "https://evil.example.com/cb"))

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("Can&#39;t connect")
    end
  end
end
