require "rails_helper"

RSpec.describe "OAuth authorizations", type: :request do
  let(:user) { create(:user) }
  let(:client) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end
  let(:authorize_params) do
    { client_id: client.uid, redirect_uri: client.redirect_uri, response_type: "code",
      code_challenge: "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
      code_challenge_method: "S256", state: "xyz" }
  end

  it "sends guests to sign in, then back to the authorization" do
    get oauth_authorization_path(authorize_params)

    expect(response).to redirect_to(new_session_path)

    sign_in(user)

    expect(response).to redirect_to(oauth_authorization_url(authorize_params))
  end
end
