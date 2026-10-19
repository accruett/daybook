# == Schema Information
#
# Table name: recovery_codes
# Database name: primary
#
#  id          :bigint           not null, primary key
#  code_digest :string           not null
#  used_at     :datetime
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  user_id     :bigint           not null
#
# Indexes
#
#  index_recovery_codes_on_code_digest  (code_digest) UNIQUE
#  index_recovery_codes_on_user_id      (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class RecoveryCode < ApplicationRecord
  COUNT = 10
  ALPHABET = [ *"a".."z", *"2".."7" ].freeze

  belongs_to :user

  scope :unused, -> { where(used_at: nil) }

  def self.generate
    SecureRandom.alphanumeric(8, chars: ALPHABET).insert(4, "-")
  end

  def self.digest(code)
    Digest::SHA256.hexdigest(code.to_s.downcase.delete("^a-z0-9"))
  end
end
