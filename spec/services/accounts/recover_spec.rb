require "rails_helper"

RSpec.describe Accounts::Recover, type: :service do
  let(:user) { create(:user, :no_email) }
  let!(:recovery_code) do
    create(:recovery_code, user:, code_digest: RecoveryCode.digest("abcd-2345"))
  end

  def recover(**overrides)
    described_class.call(username: user.username, code: "abcd-2345", password: "new-password",
      password_confirmation: "new-password", **overrides)
  end

  it "sets the new password, uses the code and signs out every session" do
    user.sessions.create!

    result = recover

    expect(result.errors).to be_empty
    expect(user.reload.authenticate("new-password")).to be_truthy
    expect(recovery_code.reload.used_at).to be_present
    expect(user.sessions).to be_empty
  end

  it "accepts the username and code in any case and spacing" do
    result = recover(username: " #{user.username.upcase} ", code: "ABCD2345")

    expect(result.errors).to be_empty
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
      recover

      expect(token.reload).to be_revoked
      expect(grant.reload).to be_revoked
    end
  end

  shared_examples "a mismatch" do
    it "refuses with the same error and changes nothing" do
      user.sessions.create!

      expect(result.errors[:base]).to eq([ "That username and code don't match" ])
      expect(user.reload.authenticate("password")).to be_truthy
      expect(user.sessions.count).to eq(1)
    end
  end

  context "with a wrong username" do
    let(:result) { recover(username: "calm-otter-9999") }

    it_behaves_like "a mismatch"
  end

  context "with a wrong code" do
    let(:result) { recover(code: "zzzz-zzzz") }

    it_behaves_like "a mismatch"
  end

  context "with a used code" do
    before { recovery_code.update!(used_at: 1.day.ago) }

    let(:result) { recover }

    it_behaves_like "a mismatch"
  end

  context "with another user's code" do
    let(:result) do
      other = create(:user, :no_email)
      create(:recovery_code, user: other, code_digest: RecoveryCode.digest("wxyz-6789"))
      recover(code: "wxyz-6789")
    end

    it_behaves_like "a mismatch"
  end

  it "refuses an account with an email" do
    email_user = create(:user)

    result = recover(username: email_user.email_address)

    expect(result.errors[:base]).to eq([ "That username and code don't match" ])
    expect(email_user.reload.authenticate("password")).to be_truthy
  end

  it "keeps the code unused when the new password is invalid" do
    result = recover(password_confirmation: "different")

    expect(result.errors).to include(:password_confirmation)
    expect(recovery_code.reload.used_at).to be_nil
    expect(user.reload.authenticate("password")).to be_truthy
  end

  it "rejects a blank new password" do
    result = recover(password: "", password_confirmation: "")

    expect(result.errors).to include(:password)
    expect(recovery_code.reload.used_at).to be_nil
  end
end
