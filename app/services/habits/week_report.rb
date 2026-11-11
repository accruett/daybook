module Habits
  class WeekReport
    QUALITY = %w[ Poor Okay Good Great ]

    def self.call(user:, days:)
      new(user:, days:).call
    end

    def initialize(user:, days:)
      @user = user
      @days = days
    end

    def call
      this_week = entries(@days)
      last_week = entries(@days.map { |day| day - 7 })

      {
        sleep: sleep_report(this_week["sleep"], last_week.fetch("sleep", [])),
        meals: meals_report(this_week["meals"], last_week.fetch("meals", []))
      }
    end

    private

    def entries(days)
      @user.entries.merge(TrackerSubscription.active).eager_load(:tracker)
        .where(logged_on: days, trackers: { user_id: nil, key: %w[ sleep meals ] })
        .group_by { |entry| entry.tracker.key }
    end

    def sleep_report(entries, earlier)
      return if entries.nil?

      minutes = nightly_average(entries)
      scores = entries.filter_map { |entry| QUALITY.index(entry.data["quality"]) }
        .map { |index| index + 1 }
      quality_score = average(scores)&.round(1)

      {
        tracker: entries.first.tracker,
        nights: entries.map(&:logged_on).uniq.size,
        minutes:,
        quality: (QUALITY[quality_score.round - 1] if quality_score),
        quality_score:,
        minutes_change: change(minutes, nightly_average(earlier))
      }
    end

    def meals_report(entries, earlier)
      return if entries.nil?

      calories = daily_average(entries, "calories")
      protein = daily_average(entries, "protein")

      {
        tracker: entries.first.tracker,
        days: entries.map(&:logged_on).uniq.size,
        calories:,
        protein:,
        calories_change: change(calories, daily_average(earlier, "calories")),
        protein_change: change(protein, daily_average(earlier, "protein"))
      }
    end

    def nightly_average(entries)
      slept = entries.filter_map do |entry|
        minutes = (Time.iso8601(entry.data["woke_at"]) - Time.iso8601(entry.data["slept_at"])) / 60
        [ entry.logged_on, minutes ] if minutes.positive?
      end
      totals = slept.group_by(&:first).values.map { |day| day.sum(&:last) }
      average(totals)&.round
    end

    def daily_average(entries, key)
      totals = entries.select { |entry| entry.data[key] }.group_by(&:logged_on).values
        .map { |day| day.sum { |entry| entry.data[key] } }
      average(totals)&.round
    end

    def average(values)
      values.sum.fdiv(values.size) if values.any?
    end

    def change(now, before)
      now - before if now && before
    end
  end
end
