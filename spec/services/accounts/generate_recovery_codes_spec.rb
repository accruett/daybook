require "rails_helper"

RSpec.describe Accounts::GenerateRecoveryCodes, type: :service do
  let(:user) { create(:user, :no_email) }

  it "returns 10 codes and stores only their digests" do
    codes = described_class.call(user)

    expect(codes.size).to eq(10)
    expect(codes.uniq.size).to eq(10)
    expect(user.recovery_codes.pluck(:code_digest))
      .to match_array(codes.map { |code| RecoveryCode.digest(code) })
  end

  it "replaces the old codes, used or not" do
    old_codes = [ create(:recovery_code, user:), create(:recovery_code, :used, user:) ]

    described_class.call(user)

    expect(user.recovery_codes.unused.count).to eq(10)
    expect(RecoveryCode.where(id: old_codes)).to be_none
  end

  it "keeps the old codes when making new ones fails" do
    old_code = create(:recovery_code, user:)
    allow(user.recovery_codes).to receive(:create!).and_raise(ActiveRecord::RecordInvalid)

    expect { described_class.call(user) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(user.recovery_codes.reload).to contain_exactly(old_code)
  end

  it "leaves other users' codes alone" do
    other_code = create(:recovery_code)

    described_class.call(user)

    expect(RecoveryCode.exists?(other_code.id)).to be(true)
  end
end
