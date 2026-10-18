require "rails_helper"

RSpec.describe SessionsHelper, type: :helper do
  describe "#device_name" do
    it "names the browser and platform" do
      session = Session.new(user_agent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) " \
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1")

      expect(helper.device_name(session)).to eq("Safari on iPhone")
    end

    it "falls back when there's no user agent" do
      expect(helper.device_name(Session.new)).to eq("Unknown browser")
    end
  end
end
