require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#toast_class" do
    it "maps flash types to toast colours" do
      expect(helper.toast_class(:notice)).to eq("toast-notice")
      expect(helper.toast_class("alert")).to eq("text-bg-danger")
      expect(helper.toast_class(:error)).to eq("text-bg-danger")
    end

    it "falls back to secondary for other types" do
      expect(helper.toast_class(:warning)).to eq("text-bg-secondary")
    end
  end
end
