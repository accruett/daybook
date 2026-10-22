# == Schema Information
#
# Table name: error_reports
# Database name: primary
#
#  id              :bigint           not null, primary key
#  backtrace       :text
#  context         :jsonb            not null
#  exception_class :string           not null
#  fingerprint     :string           not null
#  first_seen_at   :datetime         not null
#  last_seen_at    :datetime         not null
#  notified_at     :datetime
#  occurrences     :integer          default(1), not null
#  source          :string
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#
# Indexes
#
#  index_error_reports_on_fingerprint   (fingerprint) UNIQUE
#  index_error_reports_on_last_seen_at  (last_seen_at)
#
class ErrorReport < ApplicationRecord
  NOTIFY_EVERY = 1.hour
  KEEP_FOR = 30.days

  validates :fingerprint, :exception_class, :first_seen_at, :last_seen_at, presence: true

  scope :stale, -> { where(last_seen_at: ...KEEP_FOR.ago) }

  def notify?
    notified_at.nil? || notified_at < NOTIFY_EVERY.ago
  end
end
