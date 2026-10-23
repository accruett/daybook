require "rails_helper"

RSpec.describe MailDeliveryJob, type: :job do
  let(:user) { create(:user) }

  def deliver
    described_class.perform_now("PasswordsMailer", "reset", "deliver_now", args: [ user ])
  end

  it "is the job deliver_later enqueues" do
    expect { PasswordsMailer.reset(user).deliver_later }.to have_enqueued_job(described_class)
  end

  it "tries again later when the mail server times out" do
    allow_any_instance_of(Mail::TestMailer).to receive(:deliver!).and_raise(Net::ReadTimeout)

    expect { deliver }.to have_enqueued_job(described_class)
  end

  it "fails straight away when the mail server refuses the credentials" do
    allow_any_instance_of(Mail::TestMailer).to receive(:deliver!)
      .and_raise(Net::SMTPAuthenticationError.new(nil, message: "535 Authentication failed"))

    expect { deliver }.to raise_error(Net::SMTPAuthenticationError)
    expect(described_class).not_to have_been_enqueued
  end
end
