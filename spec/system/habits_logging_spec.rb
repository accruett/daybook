require "rails_helper"

RSpec.describe "Logging habits", type: :system do
  let(:user) { create(:user) }
  let(:tracker) { create(:tracker, name: "Sleep") }
  let!(:subscription) do
    create(:tracker_subscription, user:, tracker:, started_on: Date.current - 7)
  end
  let(:today) { I18n.l(Date.current, format: "%a %-d %b") }

  before { sign_in(user) }

  it "logs an entry from the week grid" do
    click_on "Sleep, #{today}: not logged yet. Add an entry"
    within "#entry-modal" do
      fill_in "Duration hours", with: "7"
      fill_in "Duration minutes", with: "30"
      click_on "Save"
    end

    expect(page).to have_text("Sleep logged.")
    expect(page).to have_no_button("Save")
    expect(page).to have_text("7h 30m")
    expect(page).to have_link("Sleep, #{today}: logged")
  end

  it "moves to the previous day with the pager and logs there" do
    click_on "Sleep, #{today}: not logged yet. Add an entry"
    within "#entry-modal" do
      click_on "Previous day"

      expect(page).to have_text(I18n.l(Date.current - 1, format: "%A, %-d %B"))
      fill_in "Duration hours", with: "7"
      click_on "Save"
    end

    expect(page).to have_text("Sleep logged.")
    expect(subscription.entries.last.logged_on).to eq(Date.current - 1)
  end

  it "keeps the modal open with an error when the duration is missing" do
    click_on "Sleep, #{today}: not logged yet. Add an entry"
    within "#entry-modal" do
      click_on "Save"

      expect(page).to have_text("Duration can't be blank")
      expect(page).to have_button("Save")
    end
    expect(Entry.count).to eq(0)
  end

  it "opens a fresh form after cancelling" do
    click_on "Sleep, #{today}: not logged yet. Add an entry"
    within "#entry-modal" do
      fill_in "Duration hours", with: "5"
      click_on "Cancel"
    end
    expect(page).to have_no_button("Save")

    click_on "Sleep, #{today}: not logged yet. Add an entry"

    expect(page).to have_field("Duration hours", with: "")
  end

  it "edits an entry from the list" do
    create(:entry, tracker_subscription: subscription, data: { duration: 45 })
    visit root_path

    click_on "Sleep entry options"
    click_on "Edit"
    within "#entry-modal" do
      fill_in "Duration hours", with: "1"
      fill_in "Duration minutes", with: "0"
      click_on "Save"
    end

    expect(page).to have_text("Entry updated.")
    expect(page).to have_text("1h")
    expect(page).to have_no_text("45m")
  end

  it "deletes an entry from the list" do
    create(:entry, tracker_subscription: subscription, data: { duration: 45 })
    visit root_path

    click_on "Sleep entry options"
    accept_confirm { click_on "Delete" }

    expect(page).to have_text("Entry deleted.")
    expect(page).to have_text("Nothing logged this week.")
  end
end
