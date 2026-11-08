require "rails_helper"

RSpec.describe Reminders::Send, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:tracker) do
    create(:tracker, name: "Reading", reminders: [ { hour: 21, text: "Did you read today?" } ])
  end
  let(:reminders) { [ { name: "Reading", text: "Did you read today?", section: "habit" } ] }

  around { |example| travel_to(Time.zone.local(2026, 11, 9, 21)) { example.run } }

  def subscribed_user(*traits, reminders_on: true, last_active_at: 1.day.ago)
    user = create(:user, *traits, reminders_on:, last_active_at:)
    create(:tracker_subscription, user:, tracker:, started_on: Date.current - 7)
    user
  end

  it "sends one email for what's due" do
    user = subscribed_user

    expect { described_class.call }
      .to have_enqueued_mail(RemindersMailer, :due).with(user, reminders).once
  end

  it "sends nothing when reminders are off, the default" do
    subscribed_user(reminders_on: false)

    expect { described_class.call }.not_to have_enqueued_mail(RemindersMailer, :due)
  end

  it "stops after 14 days without use" do
    subscribed_user(last_active_at: 15.days.ago)

    expect { described_class.call }.not_to have_enqueued_mail(RemindersMailer, :due)
  end

  it "skips no-email accounts" do
    subscribed_user(:no_email)

    expect { described_class.call }.not_to have_enqueued_mail(RemindersMailer, :due)
  end

  it "sends nothing when nothing is due" do
    subscribed_user
    travel_to(Time.zone.local(2026, 11, 9, 10))

    expect { described_class.call }.not_to have_enqueued_mail(RemindersMailer, :due)
  end
end
