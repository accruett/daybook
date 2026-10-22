module Finance
  class BudgetStatus
    def self.call(budget:, month:)
      new(budget:, month:).call
    end

    def initialize(budget:, month:)
      @budget = budget
      @month = month
    end

    def call
      return if @budget.nil?

      spent = @month[:expense][:total]
      left = @budget.amount - spent
      days_left = (@month[:date].end_of_month - Date.current).to_i + 1 if @month[:current]

      {
        amount: @budget.amount,
        spent:,
        left:,
        days_left:,
        per_day: ((left / days_left).floor if days_left && left.positive?),
        categories: categories.sort_by { |row| -row[:spent] / row[:budget] }
      }
    end

    private
      def categories
        entries = @month[:expense][:entries].group_by { |entry| entry.data["category"] }

        @budget.categories.map do |category, budget|
          spent = entries.fetch(category, []).sum { |entry| entry.data["amount"].to_d }

          { category:, budget: budget.to_d, spent:, left: budget.to_d - spent }
        end
      end
  end
end
