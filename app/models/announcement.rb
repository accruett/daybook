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
class Announcement < ApplicationRecord
  validates :title, presence: true, length: { maximum: 100 }
  validates :body, :starts_at, :ends_at, presence: true
  validates :ends_at, comparison: { greater_than: :starts_at }, if: :starts_at

  scope :live, -> { where(starts_at: ..Time.current, ends_at: Time.current..) }
end
