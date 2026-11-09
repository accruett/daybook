require "rails_helper"

RSpec.describe "Marketing page", type: :system do
  after { page.current_window.resize_to(1400, 900) }

  it "shows one way to log per slide on a phone" do
    page.current_window.resize_to(390, 844)
    visit root_path

    within "#marketing-slides" do
      expect(page).to have_text("Daybook's AI agent, powered by the AI you choose")

      click_on "Your AI app"
      expect(page).to have_text("Your own app, linked by Daybook's connector")
      expect(page).to have_no_text("Daybook's AI agent, powered by the AI you choose")

      click_on "Entry form"
      expect(page).to have_text("Add entry")
      expect(page).to have_text("Tap it in, on your phone or laptop")
    end
  end

  it "moves through the slides with the arrows, looping at the ends" do
    page.current_window.resize_to(390, 844)
    visit root_path

    within "#marketing-slides" do
      click_on "Next slide"
      expect(page).to have_text("Your own app, linked by Daybook's connector")

      click_on "Previous slide"
      expect(page).to have_text("Daybook's AI agent, powered by the AI you choose")

      click_on "Previous slide"
      expect(page).to have_text("Tap it in, on your phone or laptop")

      click_on "Next slide"
      expect(page).to have_text("Daybook's AI agent, powered by the AI you choose")
    end
  end
end
