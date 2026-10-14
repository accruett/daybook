# == Schema Information
#
# Table name: tracker_subscriptions
# Database name: primary
#
#  id         :bigint           not null, primary key
#  active     :boolean          default(TRUE), not null
#  started_on :date             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  tracker_id :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_tracker_subscriptions_on_tracker_id              (tracker_id)
#  index_tracker_subscriptions_on_user_id_and_tracker_id  (user_id,tracker_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tracker_id => trackers.id)
#  fk_rails_...  (user_id => users.id)
#
FactoryBot.define do
  factory :tracker_subscription do
    user
    tracker
    active { true }
    started_on { Date.current }

    trait :inactive do
      active { false }
    end
  end
end
