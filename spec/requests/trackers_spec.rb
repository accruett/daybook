require "rails_helper"

RSpec.describe "Trackers", type: :request do
  let(:user) { create(:user) }

  it "redirects guests to sign in" do
    get trackers_path

    expect(response).to redirect_to(new_session_path)
  end

  it "lists built-in trackers and the user's own, with their state" do
    sleep_tracker = create(:tracker, name: "Sleep")
    create(:tracker, name: "Reading", user: user)
    create(:tracker, :custom, name: "Someone else's")
    create(:tracker_subscription, user: user, tracker: sleep_tracker)
    sign_in(user)

    get trackers_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Sleep", "Reading", "Duration")
    expect(response.body).not_to include("Someone else&#39;s")
    expect(response.body).to include('aria-checked="true"', 'aria-checked="false"')
  end

  it "lists only habits, with a way back to them" do
    create(:tracker, name: "Sleep")
    create(:tracker, :finance, name: "Expense")
    sign_in(user)

    get trackers_path

    assert_select "h1", /Subscribe habits/
    assert_select "a[href=?]", root_path, text: /Back to habits/
    assert_select "h1 button[data-controller=popover][data-bs-content=?]",
      "Turning a habit off keeps everything you've already logged."
    expect(response.body).to include("Sleep")
    expect(response.body).not_to include("Expense")
  end

  it "shows what to say to Tell Daybook only once it's on" do
    create(:tracker, name: "Sleep", suggestion: "Slept from 11 pm to 7 am")
    sign_in(user)

    get trackers_path
    expect(response.body).not_to include("Slept from 11 pm to 7 am")

    user.update!(ai_provider: "anthropic")
    get trackers_path
    assert_select "article.db-card", text: /Say “Slept from 11 pm to 7 am”/
  end
end
