require "rails_helper"

RSpec.describe "Settings connected apps", type: :request do
  let(:user) { create(:user) }
  let(:claude) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end

  def connect(application, owner: user)
    OauthAccessToken.create!(application:, resource_owner_id: owner.id,
      scopes: "mcp", expires_in: 1.hour, use_refresh_token: true)
  end

  it "redirects guests to sign in" do
    get settings_connected_apps_path

    expect(response).to redirect_to(new_session_path)
  end

  it "sends the old address from expiry emails to Connected apps" do
    get "/oauth/authorized_applications"

    expect(response).to redirect_to("/settings/connected_apps")
  end

  context "when signed in" do
    before { sign_in(user) }

    it "shows as the Connected apps tab of Settings" do
      get settings_connected_apps_path

      assert_select "h1", text: "Settings"
      assert_select ".db-nav-underline a.active[aria-current=page][href=?]",
        settings_connected_apps_path, text: "Connected apps"
      assert_select ".db-nav-underline a:not(.active)[href=?]", settings_account_path,
        text: "Account"
    end

    it "shows Daybook as an Accruett product in the navbar" do
      get root_path

      assert_select ".navbar .brand-by", text: "by Accruett"
    end

    it "lists only the user's connected apps, with their host and the MCP URL" do
      connect(claude)
      connect(Doorkeeper::Application.create!(name: "Revoked app", confidential: false,
        redirect_uri: "https://revoked.example.com/cb")).revoke
      connect(Doorkeeper::Application.create!(name: "Someone else's", confidential: false,
        redirect_uri: "https://other.example.com/cb"), owner: create(:user))

      get settings_connected_apps_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Claude", "claude.ai", "http://www.example.com/mcp")
      expect(response.body).not_to include("Revoked app", "Someone else&#39;s")
    end

    it "says when each connection expires" do
      connect(claude).update!(connected_at: 48.days.ago)
      chatgpt = Doorkeeper::Application.create!(name: "ChatGPT", confidential: false,
        redirect_uri: "https://chatgpt.com/cb")
      connect(chatgpt).update!(connected_at: 89.days.ago)

      get settings_connected_apps_path

      expect(response.body).to include("Expires in 42 days", "Expires in 1 day")
    end

    it "says when nothing is connected" do
      get settings_connected_apps_path

      expect(response.body).to include("No AI apps connected yet.",
        "https://claude.ai/new#customize/connectors/yours")
    end

    it "disconnects an app so its tokens stop working" do
      token = connect(claude)

      delete settings_connected_app_path(claude)

      expect(response).to redirect_to(settings_connected_apps_path)
      expect(flash[:notice]).to eq("Claude disconnected.")
      expect(token.reload).to be_revoked

      post mcp_path, as: :json,
        headers: { "Authorization" => "Bearer #{token.plaintext_token}" },
        params: { jsonrpc: "2.0", id: 1, method: "tools/list" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "can't disconnect an app the user hasn't connected" do
      token = connect(claude, owner: create(:user))

      delete settings_connected_app_path(claude)

      expect(response).to have_http_status(:not_found)
      expect(token.reload).not_to be_revoked
    end
  end
end
