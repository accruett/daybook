require "rails_helper"

RSpec.describe Accounts::ChangePassword, type: :service do
  let(:user) { User.find(create(:user).id) }
  let!(:current_session) { user.sessions.create! }
  let!(:other_session) { user.sessions.create! }

  def change(**overrides)
    described_class.call(user:, session: current_session, password_challenge: "password",
      password: "new-password", password_confirmation: "new-password", **overrides)
  end

  it "changes the password and signs out the other sessions" do
    change

    expect(user.reload.authenticate("new-password")).to be_truthy
    expect(user.sessions).to contain_exactly(current_session)
  end

  it "keeps the old password when signing out the other sessions fails" do
    allow(user).to receive(:sessions).and_raise(ActiveRecord::StatementInvalid)

    expect { change }.to raise_error(ActiveRecord::StatementInvalid)
    expect(user.reload.authenticate("password")).to be_truthy
  end

  context "with a connected app" do
    let(:application) do
      Doorkeeper::Application.create!(name: "claude", confidential: false,
        redirect_uri: "https://claude.example.com/cb")
    end
    let!(:grant) do
      Doorkeeper::AccessGrant.create!(application:, resource_owner_id: user.id,
        expires_in: 10.minutes, redirect_uri: application.redirect_uri, scopes: "mcp")
    end
    let!(:token) do
      OauthAccessToken.create!(application:, resource_owner_id: user.id, scopes: "mcp",
        expires_in: 1.hour, use_refresh_token: true)
    end

    it "revokes its tokens and grants" do
      change

      expect(token.reload).to be_revoked
      expect(grant.reload).to be_revoked
    end

    it "keeps them when the password isn't changed" do
      change(password_challenge: "wrong")

      expect(token.reload).not_to be_revoked
      expect(grant.reload).not_to be_revoked
    end
  end

  it "rejects a wrong current password" do
    result = change(password_challenge: "wrong")

    expect(result.errors).to include(:password_challenge)
    expect(user.reload.authenticate("password")).to be_truthy
    expect(user.sessions.count).to eq(2)
  end

  it "rejects a missing current password" do
    result = change(password_challenge: nil)

    expect(result.errors).to include(:password_challenge)
    expect(user.reload.authenticate("password")).to be_truthy
  end

  it "rejects a blank new password" do
    result = change(password: "", password_confirmation: "")

    expect(result.errors).to include(:password)
    expect(user.sessions.count).to eq(2)
  end

  it "rejects a confirmation that doesn't match" do
    result = change(password_confirmation: "different")

    expect(result.errors).to include(:password_confirmation)
    expect(user.reload.authenticate("password")).to be_truthy
  end
end
