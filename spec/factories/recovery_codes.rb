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
FactoryBot.define do
  factory :recovery_code do
    user
    code_digest { RecoveryCode.digest(RecoveryCode.generate) }

    trait :used do
      used_at { Time.current }
    end
  end
end
