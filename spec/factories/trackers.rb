# == Schema Information
#
# Table name: trackers
# Database name: primary
#
#  id          :bigint           not null, primary key
#  color       :string           not null
#  description :text
#  fields      :jsonb            not null
#  icon        :string           not null
#  key         :string           not null
#  name        :string           not null
#  position    :integer          default(0), not null
#  reminders   :jsonb            not null
#  section     :string           default("habit"), not null
#  suggestion  :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  user_id     :bigint
#
# Indexes
#
#  index_trackers_on_user_id_and_key  (user_id,key) UNIQUE NULLS NOT DISTINCT
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
FactoryBot.define do
  factory :tracker do
    sequence(:key) { |n| "tracker_#{n}" }
    sequence(:name) { |n| "Tracker #{n}" }
    description { "Something worth tracking." }
    section { "habit" }
    icon { "moon-stars" }
    color { "violet" }
    position { 0 }
    fields { [ { key: "duration", label: "Duration", type: "duration", required: true } ] }

    trait :finance do
      section { "finance" }
      fields { [ { key: "amount", label: "Amount", type: "money", required: true } ] }
    end

    trait :expense do
      finance
      key { "expense" }
      name { "Expense" }
      fields do
        [ { key: "amount", label: "Amount", type: "money", required: true },
          { key: "category", label: "Category", type: "choice", required: true,
            options: %w[ Food Transport Shopping Other ] } ]
      end
    end

    trait :custom do
      user
    end
  end
end
