module Habits
  class GettingStarted
    STEPS = %w[habits entry finance agent connect notifications].freeze

    def self.call(user:)
      new(user:).call
    end

    def initialize(user:)
      @user = user
    end

    def call
      return { visible: false } if @user.getting_started["skipped_at"]

      done = {
        habits: @user.tracker_subscriptions.active.joins(:tracker).merge(Tracker.habit).exists?,
        entry: @user.entries.habit.exists?,
        finance: @user.finance_on?,
        agent: @user.agent_on?,
        connect: Doorkeeper::Application.authorized_for(@user).exists?
      }
      done[:notifications] = @user.reminders_on? if @user.email_address?
      skipped = @user.getting_started.fetch("skipped_steps", [])
      steps = done.to_h do |step, step_done|
        [ step, state(step_done, skipped.include?(step.to_s)) ]
      end

      steps.merge(
        total: steps.size,
        finished_count: steps.values.count { |state| state != :todo },
        next_step: steps.key(:todo),
        set_up: steps[:habits] == :done && steps[:entry] == :done,
        visible: steps.value?(:todo)
      )
    end

    private

    def state(done, skipped)
      if done
        :done
      elsif skipped
        :skipped
      else
        :todo
      end
    end
  end
end
