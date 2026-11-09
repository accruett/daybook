require "rails_helper"

RSpec.describe EntriesHelper, type: :helper do
  describe "#duration_parts" do
    it "splits minutes into hours and minutes" do
      expect(helper.duration_parts(90)).to eq([ 1, 30 ])
    end

    it "keeps what the user typed when it couldn't be cast" do
      expect(helper.duration_parts({ "hours" => "1", "minutes" => "abc" })).to eq(%w[ 1 abc ])
    end

    it "is blank without a value" do
      expect(helper.duration_parts(nil)).to eq([ nil, nil ])
    end
  end

  describe "#format_duration" do
    it "shows hours and minutes" do
      expect(helper.format_duration(95)).to eq("1h 35m")
      expect(helper.format_duration(120)).to eq("2h")
      expect(helper.format_duration(45)).to eq("45m")
      expect(helper.format_duration(0)).to eq("0m")
    end
  end

  describe "#entry_summary" do
    it "joins the logged values in field order" do
      tracker = build(:tracker, fields: [
        { key: "duration", label: "Duration", type: "duration", required: true },
        { key: "topic", label: "Topic", type: "text" },
        { key: "focus", label: "Focus", type: "choice", options: %w[ Low High ] }
      ])
      entry = build(:entry, data: { duration: 90, focus: "High" })

      expect(helper.entry_summary(entry, tracker)).to eq("1h 30m · High")
    end

    it "shows a sleep span with its length" do
      tracker = build(:tracker, fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true },
        { key: "quality", label: "Quality", type: "choice", options: %w[ Okay ] }
      ])
      entry = build(:entry, data: {
        slept_at: "2026-10-07T23:30:00+05:30", woke_at: "2026-10-08T06:45:00+05:30",
        quality: "Okay"
      })

      expect(helper.entry_summary(entry, tracker)).to eq("7h 15m · 23:30–06:45 · Okay")
    end

    it "says Logged when nothing was filled in" do
      tracker = build(:tracker, fields: [ { key: "topic", label: "Topic", type: "text" } ])

      expect(helper.entry_summary(build(:entry, data: {}), tracker)).to eq("Logged")
    end
  end

  describe "#entry_parts" do
    it "lists the logged values with the main one first" do
      tracker = build(:tracker, fields: [
        { key: "duration", label: "Duration", type: "duration", required: true },
        { key: "topic", label: "Topic", type: "text" },
        { key: "focus", label: "Focus", type: "choice", options: %w[ Low High ] }
      ])
      entry = build(:entry, data: { duration: 148, topic: "coding", focus: "High" })

      expect(helper.entry_parts(entry, tracker)).to eq([ "2h 28m", "coding", "High" ])
    end

    it "splits a sleep span into its length and its times" do
      tracker = build(:tracker, fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
      entry = build(:entry, data: {
        slept_at: "2026-10-08T02:00:00+05:30", woke_at: "2026-10-08T09:00:00+05:30"
      })

      expect(helper.entry_parts(entry, tracker)).to eq([ "7h", "02:00–09:00" ])
    end

    it "is empty when nothing was filled in" do
      tracker = build(:tracker, fields: [ { key: "topic", label: "Topic", type: "text" } ])

      expect(helper.entry_parts(build(:entry, data: {}), tracker)).to eq([])
    end
  end

  describe "#time_of_day_value" do
    it "formats a stored datetime for a time input" do
      expect(helper.time_of_day_value("2026-10-08T06:45:00+05:30")).to eq("06:45")
      expect(helper.time_of_day_value(nil)).to be_nil
    end

    it "keeps what was typed when it can't be read" do
      expect(helper.time_of_day_value("25:00")).to eq("25:00")
    end
  end
end
