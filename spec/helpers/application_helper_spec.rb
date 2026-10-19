require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#connection_expiry" do
    it "counts the days left on the 90-day connection" do
      expect(helper.connection_expiry(80.days.ago)).to eq("Expires in 10 days")
      expect(helper.connection_expiry(89.days.ago)).to eq("Expires in 1 day")
      expect(helper.connection_expiry(90.days.ago)).to eq("Expires today")
      expect(helper.connection_expiry(91.days.ago)).to eq("Expired")
    end
  end
end
