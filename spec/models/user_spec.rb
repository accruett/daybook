require 'rails_helper'

# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  email_address      :string           not null
#  email_confirmed_at :datetime
#  is_admin           :boolean          default(FALSE)
#  name               :string           not null
#  password_digest    :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#
# Indexes
#
#  index_users_on_email_address  (email_address) UNIQUE
#
RSpec.describe User, type: :model do
  subject(:user) { build(:user) }

  describe "associations" do
    it { is_expected.to have_many(:access_grants).dependent(:delete_all) }
    it { is_expected.to have_many(:access_tokens).dependent(:delete_all) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(100) }
    it { is_expected.to validate_presence_of(:email_address) }
    it { is_expected.to validate_uniqueness_of(:email_address).ignoring_case_sensitivity }
    it { is_expected.to allow_value("someone@example.com").for(:email_address) }
    it { is_expected.not_to allow_value("not-an-email").for(:email_address) }
    it { is_expected.to validate_length_of(:password).is_at_least(8) }

    it "does not require a password when updating other attributes" do
      user.save!
      reloaded = described_class.find(user.id)

      expect(reloaded.update(name: "New Name")).to be(true)
    end
  end

  describe "admin uniqueness" do
    it "rejects a second admin" do
      create(:user, is_admin: true)

      expect(build(:user, is_admin: true)).not_to be_valid
    end

    it "still allows regular users and updates to the admin once an admin exists" do
      admin = create(:user, is_admin: true)

      expect(build(:user)).to be_valid
      expect(admin.update(name: "Renamed")).to be(true)
    end
  end

  describe "#confirm_email!" do
    it "stamps the confirmation time once" do
      user = create(:user, :unconfirmed)

      user.confirm_email!
      confirmed_at = user.email_confirmed_at
      user.confirm_email!

      expect(user).to be_email_confirmed
      expect(user.reload.email_confirmed_at).to be_within(1.second).of(confirmed_at)
    end
  end

  describe "#finance_on?" do
    let(:user) { create(:user) }

    it "is true only with an active finance subscription" do
      create(:tracker_subscription, user: user)
      expect(user).not_to be_finance_on

      finance = create(:tracker_subscription, user: user, tracker: create(:tracker, :finance))
      expect(user).to be_finance_on

      finance.update!(active: false)
      expect(user).not_to be_finance_on
    end
  end

  describe "email normalization" do
    it "strips and downcases the email address" do
      user.email_address = "  Someone@Example.COM "

      expect(user.email_address).to eq("someone@example.com")
    end
  end
end
