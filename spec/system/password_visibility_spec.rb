require "rails_helper"

RSpec.describe "Showing a password", type: :system do
  it "shows and hides the password on sign-in" do
    visit new_session_path
    fill_in "Password", with: "secret-password"

    click_on "Show password"
    expect(page).to have_field("Password", type: "text", with: "secret-password")
    expect(page).to have_button("Show password") { |button| button["aria-pressed"] == "true" }

    click_on "Show password"
    expect(page).to have_field("Password", type: "password")
    expect(page).to have_button("Show password") { |button| button["aria-pressed"] == "false" }
  end

  it "shows each password field on its own" do
    sign_in(create(:user))
    visit settings_account_path
    fill_in "New password", with: "secret-password"
    fill_in "Confirm new password", with: "secret-password"

    click_on "Show confirm new password"
    expect(page).to have_field("Confirm new password", type: "text")
    expect(page).to have_field("New password", type: "password")
  end

  it "shows the error under a wrong current password" do
    sign_in(create(:user))
    visit settings_account_path
    fill_in "Current password", with: "wrong-password"
    fill_in "New password", with: "secret-password"
    fill_in "Confirm new password", with: "secret-password"

    click_on "Show current password"
    expect(page).to have_field("Current password", type: "text")
    click_on "Change password"

    expect(page).to have_text("Current password is invalid")
    expect(page).to have_field("Current password", type: "password")
  end

  it "hides the password again when the delete modal closes" do
    sign_in(create(:user))
    visit settings_account_path
    click_on "Delete account"

    within "#delete-account-modal" do
      fill_in "Current password", with: "secret-password"
      click_on "Show password to delete account"
      expect(page).to have_field("Current password", type: "text")
      click_on "Cancel"
    end
    expect(page).to have_no_css("#delete-account-modal.show")

    click_on "Delete account"
    within "#delete-account-modal" do
      expect(page).to have_field("Current password", type: "password")
    end
  end
end
