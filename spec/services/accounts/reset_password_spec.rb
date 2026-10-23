require "rails_helper"

RSpec.describe Accounts::ResetPassword, type: :service do
  let(:user) { create(:user, :unconfirmed) }

  def reset(**overrides)
    described_class.call(user:, password: "new-password", password_confirmation: "new-password",
      **overrides)
  end

  it "sets the new password, confirms the email and signs out every session" do
    user.sessions.create!

    result = reset

    expect(result.errors).to be_empty
    expect(user.reload.authenticate("new-password")).to be_truthy
    expect(user.email_confirmed?).to be(true)
    expect(user.sessions).to be_empty
  end

  it "keeps the first confirmation time of a confirmed email" do
    confirmed = create(:user, email_confirmed_at: 1.week.ago)

    expect { described_class.call(user: confirmed, password: "new-password",
      password_confirmation: "new-password") }
      .not_to change { confirmed.reload.email_confirmed_at }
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
      reset

      expect(token.reload).to be_revoked
      expect(grant.reload).to be_revoked
    end

    it "keeps them when the new password is invalid" do
      reset(password_confirmation: "different")

      expect(token.reload).not_to be_revoked
      expect(grant.reload).not_to be_revoked
    end
  end

  it "changes nothing when the new password is invalid" do
    user.sessions.create!

    result = reset(password_confirmation: "different")

    expect(result.errors).to include(:password_confirmation)
    expect(user.reload.authenticate("password")).to be_truthy
    expect(user.email_confirmed?).to be(false)
    expect(user.sessions.count).to eq(1)
  end
end
