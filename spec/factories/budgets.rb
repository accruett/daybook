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
FactoryBot.define do
  factory :budget do
    user
    month { Date.current }
    amount { 30_000 }
    categories { {} }
  end
end
