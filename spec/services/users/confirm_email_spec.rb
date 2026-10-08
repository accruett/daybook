require "rails_helper"

RSpec.describe Users::ConfirmEmail, type: :service do
  let(:user) { create(:user, :unconfirmed) }
  let(:token) { user.generate_token_for(:email_confirmation) }

  it "confirms the user's email and returns the user" do
    expect(described_class.call(token)).to eq(user)
    expect(user.reload.email_confirmed_at).to be_present
  end

  it "returns nil for an invalid token" do
    expect(described_class.call("bogus")).to be_nil
  end

  it "returns nil once the email address has changed" do
    token
    user.update!(email_address: "new@example.com")

    expect(described_class.call(token)).to be_nil
    expect(user.reload.email_confirmed?).to be(false)
  end
end
