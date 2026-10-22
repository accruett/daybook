require "rails_helper"

RSpec.describe Accounts::ConfirmRecoveryCodes, type: :service do
  let(:user) { create(:user, :no_email, recovery_codes_saved_at: nil) }
  let!(:code) { create(:recovery_code, user:, code_digest: RecoveryCode.digest("abcd-2345")) }

  it "marks the codes saved without using up the code typed" do
    described_class.call(user:, code: "ABCD 2345")

    expect(user.reload.recovery_codes_saved_at).to be_present
    expect(code.reload.used_at).to be_nil
  end

  it "refuses a code that isn't the user's" do
    create(:recovery_code, code_digest: RecoveryCode.digest("zzzz-2345"))

    result = described_class.call(user:, code: "zzzz-2345")

    expect(result.errors[:code]).to eq([ "isn't one of your codes" ])
    expect(user.reload.recovery_codes_saved_at).to be_nil
  end

  it "refuses a code that's been used" do
    code.update!(used_at: 1.day.ago)

    result = described_class.call(user:, code: "abcd-2345")

    expect(result.errors).to include(:code)
    expect(user.reload.recovery_codes_saved_at).to be_nil
  end
end
