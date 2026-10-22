module Finance
  class CopyBudget
    def self.call(user:, month:)
      new(user:, month:).call
    end

    def initialize(user:, month:)
      @user = user
      @month = month.beginning_of_month
    end

    def call
      @user.budgets.find_by(month: @month) || copy
    end

    private
      def copy
        return unless @month == Date.current.beginning_of_month

        latest = @user.budgets.as_of(@month).first
        return if latest.nil?

        @user.budgets.create_or_find_by!(month: @month) do |budget|
          budget.amount = latest.amount
          budget.categories = latest.categories
        end
      end
  end
end
