require "rails_helper"

RSpec.describe "OAuth client registration", type: :request do
  let(:params) do
    { client_name: "Claude", redirect_uris: [ "https://claude.ai/api/mcp/auth_callback" ],
      grant_types: [ "authorization_code", "refresh_token" ],
      token_endpoint_auth_method: "none" }
  end

  it "registers a public client" do
    expect { post oauth_registration_path, params:, as: :json }
      .to change(Doorkeeper::Application, :count).by(1)

    client = Doorkeeper::Application.last
    expect(response).to have_http_status(:created)
    expect(response.parsed_body).to eq(
      "client_id" => client.uid,
      "client_name" => "Claude",
      "redirect_uris" => [ "https://claude.ai/api/mcp/auth_callback" ],
      "grant_types" => [ "authorization_code", "refresh_token" ],
      "response_types" => [ "code" ],
      "token_endpoint_auth_method" => "none",
      "client_id_issued_at" => client.created_at.to_i
    )
    expect(client).not_to be_confidential
    expect(client.secret).to be_nil
  end

  it "accepts several redirect URIs, including localhost over http" do
    post oauth_registration_path, as: :json, params: params.merge(
      redirect_uris: [ "https://claude.ai/api/mcp/auth_callback", "http://localhost:6274/callback" ]
    )

    expect(response.parsed_body["redirect_uris"])
      .to eq([ "https://claude.ai/api/mcp/auth_callback", "http://localhost:6274/callback" ])
  end

  it "accepts loopback IP redirect URIs over http" do
    post oauth_registration_path, as: :json, params: params.merge(
      redirect_uris: [ "http://127.0.0.1:33418/callback", "http://[::1]:33418/callback" ]
    )

    expect(response).to have_http_status(:created)
  end

  it "shortens a long client name" do
    post oauth_registration_path, params: params.merge(client_name: "a" * 300), as: :json

    expect(response.parsed_body["client_name"].length).to eq(100)
  end

  it "names a client that sends no name after its redirect host" do
    post oauth_registration_path, params: params.except(:client_name), as: :json

    expect(response.parsed_body["client_name"]).to eq("claude.ai")
  end

  it "rejects a malformed redirect URI from a client that sends no name" do
    post oauth_registration_path, as: :json,
      params: params.except(:client_name).merge(redirect_uris: [ "https://exa mple.com" ])

    expect(response).to have_http_status(:bad_request)
    expect(response.parsed_body["error"]).to eq("invalid_redirect_uri")
  end

  it "rejects a missing redirect URI" do
    expect { post oauth_registration_path, params: params.except(:redirect_uris), as: :json }
      .not_to change(Doorkeeper::Application, :count)

    expect(response).to have_http_status(:bad_request)
    expect(response.parsed_body["error"]).to eq("invalid_redirect_uri")
  end

  it "rejects a non-https redirect URI" do
    post oauth_registration_path, as: :json,
      params: params.merge(redirect_uris: [ "http://evil.example.com/callback" ])

    expect(response).to have_http_status(:bad_request)
    expect(response.parsed_body["error"]).to eq("invalid_redirect_uri")
  end

  context "when rate limited" do
    it "refuses to register" do
      allow(Oauth::RegistrationsController.cache_store).to receive(:increment).and_return(11)

      post oauth_registration_path, params:, as: :json

      expect(response).to have_http_status(:too_many_requests)
    end
  end
end
