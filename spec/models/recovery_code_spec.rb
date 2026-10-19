require "rails_helper"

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
RSpec.describe RecoveryCode, type: :model do
  it "generates codes of 8 base32 characters split by a dash" do
    expect(described_class.generate).to match(/\A[a-z2-7]{4}-[a-z2-7]{4}\z/)
  end

  it "digests a code the same however it is typed" do
    expect(described_class.digest(" K7QP2MZD ")).to eq(described_class.digest("k7qp-2mzd"))
    expect(described_class.digest("k7qp-2mzd")).not_to eq(described_class.digest("k7qp-2mze"))
  end

  it "finds the unused codes" do
    unused = create(:recovery_code)
    create(:recovery_code, :used)

    expect(described_class.unused).to contain_exactly(unused)
  end
end
