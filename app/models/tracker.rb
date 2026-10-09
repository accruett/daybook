# == Schema Information
#
# Table name: trackers
#
#  id          :bigint           not null, primary key
#  color       :string           not null
#  description :text
#  fields      :jsonb            not null
#  icon        :string           not null
#  key         :string           not null
#  name        :string           not null
#  position    :integer          default(0), not null
#  section     :string           default("habit"), not null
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
class Tracker < ApplicationRecord
  COLORS = %w[ green blue violet orange red teal ].freeze
  KEY_FORMAT = /\A[a-z][a-z0-9_]*\z/

  # Null for the built-in catalogue, set for a tracker the user made.
  belongs_to :user, optional: true
  has_many :tracker_subscriptions, dependent: :destroy

  # Habits show on Today; money trackers live on their own page.
  enum :section, { habit: "habit", money: "money" }, validate: true

  # String keys in memory too, matching what jsonb gives back after a reload.
  normalizes :fields, with: ->(fields) {
    fields.is_a?(Array) ? fields.map { |f| f.is_a?(Hash) ? f.deep_stringify_keys : f } : fields
  }

  validates :key, presence: true, length: { maximum: 50 }, format: { with: KEY_FORMAT },
    uniqueness: { scope: :user_id }
  validates :name, presence: true, length: { maximum: 100 }
  validates :icon, presence: true
  validates :color, inclusion: { in: COLORS }
  validates :fields, tracker_fields: true

  scope :ordered, -> { order(:position, :name) }
  scope :built_in, -> { where(user_id: nil) }
  scope :available_to, ->(user) { built_in.or(where(user: user)) }

  def built_in?
    user_id.nil?
  end

  def field_labels
    fields.map { |field| field["label"] }
  end
end
