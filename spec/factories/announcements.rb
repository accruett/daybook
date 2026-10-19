# == Schema Information
#
# Table name: announcements
# Database name: primary
#
#  id         :bigint           not null, primary key
#  body       :text             not null
#  ends_at    :datetime         not null
#  starts_at  :datetime         not null
#  title      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_announcements_on_starts_at_and_ends_at  (starts_at,ends_at)
#
FactoryBot.define do
  factory :announcement do
    title { "Scheduled maintenance" }
    body { "Daybook will be down for a few minutes on Sunday night." }
    starts_at { 1.day.ago }
    ends_at { 1.day.from_now }
  end
end
