require "rails_helper"

RSpec.describe "Notification settings", type: :request do
  let(:user) { create(:user) }

  describe "signed in" do
    before { sign_in(user) }

    it "shows the tab, with reminders off by default and times for what's tracked" do
      tracker = create(:tracker, name: "Reading", reminders: [ { hour: 21, text: "Read today?" } ])
      create(:tracker_subscription, user:, tracker:)

      get settings_notifications_path

      expect(response).to have_http_status(:ok)
      assert_select ".db-segmented a[aria-current=page]", text: "Notifications"
      assert_select "button[role=switch][aria-checked=false]"
      assert_select "input[name='user[reminders_on]'][value=true]"
      assert_select ".db-group-title", text: "9pm"
      assert_select ".db-list", text: /Read today\?/
    end

    it "marks a weekly reminder" do
      tracker = create(:tracker, reminders: [ { hour: 21, wday: 1, text: "Income?" } ])
      create(:tracker_subscription, user:, tracker:)

      get settings_notifications_path

      assert_select ".badge", text: "Mondays"
    end

    it "points to habits when nothing is tracked" do
      get settings_notifications_path

      assert_select "a[href=?]", trackers_path, text: "Choose your habits"
    end

    it "turns reminders on and off" do
      patch settings_notifications_path, params: { user: { reminders_on: "true" } }

      expect(response).to redirect_to(settings_notifications_path)
      expect(flash[:notice]).to eq("Reminder emails are on.")
      expect(user.reload.reminders_on).to be(true)

      patch settings_notifications_path, params: { user: { reminders_on: "false" } }

      expect(flash[:notice]).to eq("Reminder emails are off.")
      expect(user.reload.reminders_on).to be(false)
    end
  end

  it "has no switch for a no-email account" do
    sign_in(create(:user, :no_email))

    get settings_notifications_path

    expect(response.body).to include("aren't available on a no-email account")
    assert_select "button[role=switch]", count: 0
  end

  it "refuses to turn reminders on for a no-email account" do
    no_email_user = create(:user, :no_email)
    sign_in(no_email_user)

    patch settings_notifications_path, params: { user: { reminders_on: "true" } }

    expect(response).to have_http_status(:not_found)
    expect(no_email_user.reload.reminders_on).to be(false)
  end

  it "sends guests to sign in" do
    get settings_notifications_path

    expect(response).to redirect_to(new_session_path)
  end

  describe "unsubscribing from an email link" do
    let(:token) { user.generate_token_for(:reminders_unsubscribe) }

    before { user.update!(reminders_on: true) }

    it "asks first, so a mail scanner opening the link changes nothing" do
      get unsubscribe_settings_notifications_path(token:)

      expect(response).to have_http_status(:ok)
      assert_select "button", text: "Turn off reminders"
      expect(user.reload.reminders_on).to be(true)
    end

    it "turns reminders off without signing in" do
      post unsubscribe_settings_notifications_path(token:)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Reminders are off")
      expect(user.reload.reminders_on).to be(false)
    end

    it "accepts a one-click POST from a mail provider, which has no CSRF token" do
      ActionController::Base.allow_forgery_protection = true

      post unsubscribe_settings_notifications_path(token:),
        params: { "List-Unsubscribe" => "One-Click" },
        headers: { "User-Agent" => "Mail-Provider/1.0" }

      expect(response).to have_http_status(:ok)
      expect(user.reload.reminders_on).to be(false)
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "refuses a bad token" do
      get unsubscribe_settings_notifications_path(token: "nope")
      expect(response).to have_http_status(:not_found)

      post unsubscribe_settings_notifications_path(token: "nope")
      expect(response).to have_http_status(:not_found)
      expect(user.reload.reminders_on).to be(true)
    end
  end
end
