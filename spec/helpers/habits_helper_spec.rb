require "rails_helper"

RSpec.describe HabitsHelper, type: :helper do
  let(:tracker) { build(:tracker, name: "Sleep") }

  describe "#week_cell_label" do
    it "offers to add an entry on a loggable day that isn't logged" do
      day = { date: Date.new(2026, 10, 22), state: :today, loggable: true }

      expect(helper.week_cell_label(tracker, day))
        .to eq("Sleep, Thu 22 Oct: not logged yet. Add an entry")
    end

    it "only names the state of a logged day" do
      day = { date: Date.new(2026, 10, 20), state: :logged, loggable: true }

      expect(helper.week_cell_label(tracker, day)).to eq("Sleep, Tue 20 Oct: logged")
    end
  end

  describe "#week_range_label" do
    it "names the month once when the week stays in one month" do
      week = { days: Date.new(2026, 10, 19).all_week.to_a }

      expect(helper.week_range_label(week)).to eq("19–25 Oct")
    end

    it "names both months when the week crosses a month" do
      week = { days: Date.new(2026, 10, 26).all_week.to_a }

      expect(helper.week_range_label(week)).to eq("26 Oct – 1 Nov")
    end
  end
end
