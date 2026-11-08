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
# A user's choice to track a tracker. Switching it off sets active to false; the row (and later
# the user's entries) are kept.
class TrackerSubscription < ApplicationRecord
  belongs_to :user
  belongs_to :tracker
  has_many :entries, dependent: :destroy

  scope :active, -> { where(active: true) }
  scope :in_catalogue_order, -> {
    eager_load(:tracker).order("trackers.section DESC", "trackers.position")
  }

  validates :started_on, presence: true
  validates :tracker_id, uniqueness: { scope: :user_id }
  validate :tracker_available_to_user

  def loggable_on?(date)
    if !active?
      false
    elsif tracker.finance?
      date <= Date.current
    else
      date.between?(started_on, Date.current)
    end
  end

  private

  def tracker_available_to_user
    return if tracker.nil? || tracker.built_in? || tracker.user_id == user_id

    errors.add(:tracker, :invalid)
  end
end
