module Finance
  class Month
    def self.call(user:, month: Date.current)
      new(user:, month:).call
    end

    def initialize(user:, month:)
      @user = user
      @date = [ month, Date.current ].min.beginning_of_month
    end

    def call
      income, expense, investment = %w[ income expense investment ].map { |key| tracker(key) }

      {
        date: @date,
        current: @date == Date.current.beginning_of_month,
        income:,
        expense:,
        investment:,
        left_over: income[:total] - expense[:total] - investment[:total]
      }
    end

    private

    def tracker(key)
      entries = @user.entries.finance.includes(:tracker).where(tracker: { key: })
        .where(logged_on: @date.all_month).order(logged_on: :desc, created_at: :desc).to_a

      { entries:, total: entries.sum { |entry| entry.data["amount"].to_d } }
    end
  end
end
