# == Schema Information
#
# Table name: entries
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  data                    :jsonb            not null
#  logged_on               :date             not null
#  note                    :text
#  source                  :string           default("web"), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  source_id               :bigint
#  tracker_subscription_id :bigint           not null
#
# Indexes
#
#  index_entries_on_tracker_subscription_id_and_logged_on  (tracker_subscription_id,logged_on)
#
# Foreign Keys
#
#  fk_rails_...  (tracker_subscription_id => tracker_subscriptions.id)
#
FactoryBot.define do
  factory :entry do
    tracker_subscription { association :tracker_subscription, started_on: Date.current - 7 }
    logged_on { Date.current }
    data { { duration: 45 } }
    note { nil }
  end
end
