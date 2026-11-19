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
class Entry < ApplicationRecord
  belongs_to :tracker_subscription
  has_one :tracker, through: :tracker_subscription

  delegate :user, to: :tracker_subscription

  enum :source, { web: "web", mcp: "mcp", agent: "agent" }, validate: true

  normalizes :data, with: ->(data) { data.is_a?(Hash) ? data.deep_stringify_keys : data }
  normalizes :note, with: ->(note) { note.strip.presence }

  validates :logged_on, presence: true
  validates :note, length: { maximum: 300 }
  validates :data, entry_data: true
  validate :loggable, if: -> { new_record? || logged_on_changed? }

  scope :chronological, -> { order(:created_at, :id) }
  scope :habit, -> { joins(:tracker).where(tracker: { section: "habit" }) }
  scope :finance, -> { joins(:tracker).where(tracker: { section: "finance" }) }

  private

  def loggable
    return if tracker_subscription.nil? || logged_on.nil?

    if persisted? && !tracker_subscription.active?
      errors.add(:logged_on, "can't move to another day while the tracker is switched off")
    elsif !tracker_subscription.loggable_on?(logged_on)
      errors.add(:logged_on, "isn't a day you can log")
    end
  end
end
