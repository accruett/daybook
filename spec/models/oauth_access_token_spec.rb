require "rails_helper"

RSpec.describe OauthAccessToken, type: :model do
  let(:user) { create(:user) }
  let(:claude) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end

  def connect(application: claude, owner: user, **attributes)
    described_class.create!(application:, resource_owner_id: owner.id, scopes: "mcp",
      expires_in: 1.hour, use_refresh_token: true, **attributes)
  end

  describe "a new connection" do
    it "revokes the user's earlier tokens for that client only" do
      earlier = connect
      other_client = connect(application: Doorkeeper::Application.create!(name: "ChatGPT",
        confidential: false, redirect_uri: "https://chatgpt.com/cb"))
      other_user = connect(owner: create(:user))

      connect

      expect(earlier.reload).to be_revoked
      expect(other_client.reload).not_to be_revoked
      expect(other_user.reload).not_to be_revoked
    end
  end

  describe "a refresh" do
    it "leaves the token it replaces to Doorkeeper's rotation" do
      earlier = connect

      connect(previous_refresh_token: earlier.refresh_token)

      expect(earlier.reload).not_to be_revoked
    end
  end
end
