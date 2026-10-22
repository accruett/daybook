# == Schema Information
#
# Table name: budgets
# Database name: primary
#
#  id         :bigint           not null, primary key
#  amount     :decimal(12, 2)   not null
#  categories :jsonb            not null
#  month      :date             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_budgets_on_user_id_and_month  (user_id,month) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class Budget < ApplicationRecord
  CATEGORIES = [ "Food", "Groceries", "Transport", "Rent", "Utilities", "EMI", "Insurance",
                 "Subscriptions", "Shopping", "Health", "Entertainment", "Education", "Travel",
                 "Tax", "Lent to someone", "Household help", "Personal care", "Gifts given",
                 "Other" ].freeze

  belongs_to :user

  normalizes :month, with: ->(month) { month.beginning_of_month }

  scope :as_of, ->(month) { where(month: ..month).order(month: :desc) }

  validates :amount, numericality: { greater_than: 0, less_than: 10**10 }
  validate :categories_are_expense_amounts
  validate :categories_fit_in_amount

  private
    def categories_are_expense_amounts
      categories.each do |category, amount|
        if CATEGORIES.exclude?(category)
          errors.add(:categories, "has an unknown category: #{category}")
        elsif !EntryDataValidator.amount?(amount)
          errors.add(:"categories.#{category}", "must be an amount above 0")
        end
      end
    end

    def categories_fit_in_amount
      total = categories.values.grep(Numeric).sum(&:to_d)
      return if amount.nil? || total <= amount

      errors.add(:categories, "add up to more than the monthly budget")
    end
end
