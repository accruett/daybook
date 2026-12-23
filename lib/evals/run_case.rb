module Evals
  class RunCase
    def self.call(eval_case:, provider:)
      new(eval_case:, provider:).call
    end

    def initialize(eval_case:, provider:)
      @eval_case = eval_case
      @provider = provider
    end

    def call
      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        user = create_user
        log_entries_before(user)
        result = ask(user)
        raise ActiveRecord::Rollback
      end
      result
    end

    private

    def create_user
      user = User.create!(
        name: "Eval", email_address: "eval-#{SecureRandom.hex(4)}@example.com",
        password: SecureRandom.hex, ai_provider: @provider
      )
      Tracker.built_in.each do |tracker|
        user.tracker_subscriptions.create!(tracker:, started_on: 14.days.ago.to_date)
      end
      user
    end

    def log_entries_before(user)
      @eval_case[:before].each do |entry|
        subscription = user.tracker_subscriptions.joins(:tracker)
          .find_by!(trackers: { key: entry["tracker"] })
        subscription.entries.create!(
          logged_on: entry["logged_on"], data: entry["data"], note: entry["note"], source: "web"
        )
      end
    end

    def ask(user)
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      Agents::Ask.call(user:, text: @eval_case[:say])
      seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at
      request = user.agent_requests.sole

      {
        entries: entries_after(user),
        asked: request.asked,
        error: request.error,
        reply: request.reply,
        transcript: request.transcript,
        input_tokens: request.input_tokens,
        output_tokens: request.output_tokens,
        cost: request.cost.to_f,
        seconds: seconds.round(1)
      }
    end

    def entries_after(user)
      user.entries.includes(:tracker).order(:id).map do |entry|
        {
          "tracker" => entry.tracker.key, "logged_on" => entry.logged_on.iso8601,
          "data" => entry.data, "note" => entry.note
        }
      end
    end
  end
end
