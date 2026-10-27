require "rails_helper"

RSpec.describe FinanceHelper, type: :helper do
  it "formats rupees with Indian grouping" do
    expect(helper.rupees(999)).to eq("₹999")
    expect(helper.rupees(123_456)).to eq("₹1,23,456")
    expect(helper.rupees(12_345_678)).to eq("₹1,23,45,678")
  end

  it "shows paise only when there are some" do
    expect(helper.rupees(380.5)).to eq("₹380.50")
    expect(helper.rupees(BigDecimal("80000.0"))).to eq("₹80,000")
  end

  it "shows a minus sign for negative amounts" do
    expect(helper.rupees(-1_500)).to eq("-₹1,500")
  end

  it "lists an expense's details category first, with long text cut short" do
    load Rails.root.join("db/seeds/trackers.rb")
    expense = Tracker.built_in.find_by(key: "expense")
    tracker_subscription = create(:tracker_subscription, tracker: expense)
    entry = create(:entry, tracker_subscription:, data: { "amount" => 450, "category" => "Food",
      "payment_method" => "UPI", "item" => "Lunch with the whole team after the long review",
      "merchant" => "Office canteen" })

    expect(helper.finance_entry_details(entry))
      .to eq([ "Food", "UPI", "Lunch with the whole team after the l...", "Office canteen" ])
  end
end
