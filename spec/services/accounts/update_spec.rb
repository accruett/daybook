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

  it "keeps a no-email account's name as its username" do
    no_email = create(:user, :no_email, username: "calm-otter-4821")

    result = described_class.call(user: no_email, name: "Asha Rao")

    expect(result.errors[:name]).to eq([ "can't be changed on a no-email account" ])
    expect(no_email.reload.name).to eq("calm-otter-4821")
  end
end
