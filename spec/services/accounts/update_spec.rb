require "rails_helper"

RSpec.describe Accounts::Update, type: :service do
  let(:user) { create(:user, name: "Asha Rao") }

  it "changes the name" do
    described_class.call(user:, name: "Asha R.")

    expect(user.reload.name).to eq("Asha R.")
  end

  it "returns the user with errors when the name is blank" do
    result = described_class.call(user:, name: "")

    expect(result.errors).to include(:name)
    expect(user.reload.name).to eq("Asha Rao")
  end
end
