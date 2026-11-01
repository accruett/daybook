require "rails_helper"

RSpec.describe "Accru AI panel", type: :system do
  let(:user) { create(:user, ai_provider: "anthropic") }

  before { create(:tracker_subscription, user:, started_on: Date.current - 7) }
  after { page.current_window.resize_to(1400, 900) }

  it "closes on a phone after typing in the box" do
    page.current_window.resize_to(390, 844)
    sign_in(user)
    click_on "Ask Accru AI"
    fill_in "What should be logged, changed or deleted?", with: "Slept 7 hours"
    within "#agent-panel" do
      click_on "Close"
    end

    expect(page).to have_no_css("#agent-panel.show")
    expect(page).to have_button("Ask Accru AI")
  end
end
