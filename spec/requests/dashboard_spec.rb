require "rails_helper"

RSpec.describe "Dashboard", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  it "redirects guests to sign in" do
    get root_path

    expect(response).to redirect_to(new_session_path)
  end

  it "greets the user with today's date" do
    sign_in(user)

    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Good evening", "Thursday, 8 October 2026")
  end

  it "asks a user without trackers to choose some" do
    sign_in(user)

    get root_path

    expect(response.body).to include("Choose habits to track")
  end

  it "asks a user with only money trackers to choose habits" do
    create(:tracker_subscription, user: user, tracker: create(:tracker, :money))
    sign_in(user)

    get root_path

    expect(response.body).to include("Choose habits to track", "Pick the habits")
  end

  context "with active habit trackers" do
    before do
      create(:tracker_subscription, user: user, tracker: create(:tracker, name: "Sleep"),
        started_on: Date.new(2026, 9, 1))
      sign_in(user)
    end

    it "shows today's log and this week" do
      get root_path

      expect(response.body).to include("Today's log", "This week", "5–11 Oct")
      expect(response.body).to include("Sleep, Tue 6 Oct: missed")
      expect(response.body).not_to include("Choose habits to track")
    end

    it "shows an earlier week" do
      get root_path(week: "2026-09-28")

      expect(response.body).to include("28 Sep – 4 Oct")
      expect(response.body).to include(root_path(week: "2026-10-05"))
    end

    it "falls back to this week for an invalid week" do
      get root_path(week: "not-a-date")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("This week")
    end
  end
end
