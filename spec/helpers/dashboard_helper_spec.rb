require "rails_helper"

RSpec.describe DashboardHelper, type: :helper do
  describe "#greeting" do
    it "greets by time of day" do
      expect(helper.greeting(Time.zone.local(2026, 10, 8, 0))).to eq("Good morning")
      expect(helper.greeting(Time.zone.local(2026, 10, 8, 11, 59))).to eq("Good morning")
      expect(helper.greeting(Time.zone.local(2026, 10, 8, 12))).to eq("Good afternoon")
      expect(helper.greeting(Time.zone.local(2026, 10, 8, 17))).to eq("Good evening")
    end
  end
end
