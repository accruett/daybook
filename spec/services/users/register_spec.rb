require "rails_helper"

RSpec.describe Users::Register, type: :service do
  let(:attributes) do
    {
      name: "Asha Rao",
      email_address: "asha@example.com",
      password: "password123",
      password_confirmation: "password123"
    }
  end

  it "creates a user" do
    user = nil

    expect { user = described_class.call(attributes) }.to change(User, :count).by(1)
    expect(user).to be_persisted
    expect(user.name).to eq("Asha Rao")
  end

  it "leaves the user unconfirmed and emails a confirmation link" do
    user = nil

    expect { user = described_class.call(attributes) }
      .to have_enqueued_mail(UsersMailer, :email_confirmation)
    expect(user.email_confirmed?).to be(false)
  end

  it "sends no email when the input is invalid" do
    expect { described_class.call(attributes.merge(password_confirmation: "different")) }
      .not_to have_enqueued_mail
  end

  it "returns an unsaved user with errors when the input is invalid" do
    user = nil

    expect {
      user = described_class.call(attributes.merge(password_confirmation: "different"))
    }.not_to change(User, :count)
    expect(user).not_to be_persisted
    expect(user.errors).to include(:password_confirmation)
  end

  it "rejects an email address that is already taken" do
    create(:user, email_address: "asha@example.com")

    user = described_class.call(attributes.merge(email_address: "ASHA@example.com"))

    expect(user.errors).to include(:email_address)
  end

  it "returns an email error when a concurrent sign-up wins the unique index" do
    create(:user, email_address: "asha@example.com")
    # Let the uniqueness validation pass, as it would for two simultaneous requests.
    allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator)
      .to receive(:validate_each)

    user = described_class.call(attributes)

    expect(user).not_to be_persisted
    expect(user.errors.of_kind?(:email_address, :taken)).to be(true)
  end
end
