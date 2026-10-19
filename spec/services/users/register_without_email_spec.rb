require "rails_helper"

RSpec.describe Users::RegisterWithoutEmail, type: :service do
  def register(password_confirmation: "password123", no_email_warning: "1")
    described_class.call(username: "calm-otter-4821", password: "password123",
      password_confirmation:, no_email_warning:)
  end

  it "creates a no-email user named after the username, with no codes saved yet" do
    user = register

    expect(user).to be_persisted
    expect(user).to have_attributes(username: "calm-otter-4821", name: "calm-otter-4821",
      email_address: nil, recovery_codes_saved_at: nil)
    expect(user.authenticate("password123")).to be_truthy
  end

  it "refuses to create the account without the warning ticked" do
    user = register(no_email_warning: "0")

    expect(user).not_to be_persisted
    expect(user.errors.full_messages_for(:no_email_warning)).to eq([ "This box must be ticked" ])
  end

  it "refuses passwords that don't match" do
    user = register(password_confirmation: "different")

    expect(user).not_to be_persisted
    expect(user.errors).to include(:password_confirmation)
  end
end
