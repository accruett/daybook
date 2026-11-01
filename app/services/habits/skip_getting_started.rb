module Habits
  class SkipGettingStarted
    def self.call(user:, step: nil)
      new(user:, step:).call
    end

    def initialize(user:, step:)
      @user = user
      @step = step
    end

    def call
      getting_started = @user.getting_started

      if @step.nil?
        @user.update!(getting_started: getting_started.merge("skipped_at" => Time.current))
      elsif GettingStarted::STEPS.include?(@step)
        skipped = getting_started.fetch("skipped_steps", []) | [ @step ]
        @user.update!(getting_started: getting_started.merge("skipped_steps" => skipped))
      else
        false
      end
    end
  end
end
