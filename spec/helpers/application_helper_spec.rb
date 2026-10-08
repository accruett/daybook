require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#flash_class" do
    it "maps flash types to Bootstrap alert colours" do
      expect(helper.flash_class(:notice)).to eq("alert-success")
      expect(helper.flash_class(:alert)).to eq("alert-danger")
      expect(helper.flash_class("error")).to eq("alert-danger")
      expect(helper.flash_class(:warning)).to eq("alert-warning")
    end

    it "falls back to info for unknown types" do
      expect(helper.flash_class(:something)).to eq("alert-info")
    end
  end
end
