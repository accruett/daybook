require "rails_helper"

RSpec.describe Users::ResendEmailConfirmation, type: :service do
  it "queues the confirmation email for an unconfirmed user" do
    user = create(:user, :unconfirmed)

    expect { described_class.call(user.email_address) }
      .to have_enqueued_mail(UsersMailer, :email_confirmation)
  end

  it "sends nothing to a confirmed user" do
    user = create(:user)

    expect { described_class.call(user.email_address) }.not_to have_enqueued_mail
  end

  it "sends nothing for an unknown email" do
    expect { described_class.call("nobody@example.com") }.not_to have_enqueued_mail
  end
end
