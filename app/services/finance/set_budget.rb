module Finance
  class SetBudget
    def self.call(user:, month:, amount:, categories: nil)
      new(user:, month:, amount:, categories:).call
    end

    def initialize(user:, month:, amount:, categories:)
      @user = user
      @month = month
      @amount = amount
      @categories = categories&.to_h&.compact_blank
    end

    def call
      save(@user.budgets.find_or_initialize_by(month: @month))
    rescue ActiveRecord::RecordNotUnique
      save(@user.budgets.find_by!(month: @month))
    end

    private
      def save(budget)
        budget.update({ amount: @amount, categories: }.compact)
        budget
      end

      def categories
        @categories&.transform_values { |value| Entries::CastData.number(value) }
      end
  end
end
