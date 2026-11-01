require "rails_helper"

RSpec.describe "Finance", type: :system do
  let(:user) { create(:user) }

  before do
    create(:tracker, :finance, key: "income", name: "Income", position: 0)
    create(:tracker, :expense, position: 1)
    create(:tracker, :finance, key: "investment", name: "Investment", position: 2)
    Finance::Enable.call(user:)
    sign_in(user)
  end

  it "logs an expense from the month summary" do
    click_on "Finance"
    click_on "Spent (Expenses)"
    within "#entry-modal" do
      fill_in "Amount", with: "450"
      select "Food", from: "Category"
      click_on "Save"
    end

    expect(page).to have_text("Expense logged.")
    expect(page).to have_no_button("Save")
    expect(page).to have_text("₹450")
  end
end
