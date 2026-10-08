require 'rails_helper'

# == Schema Information
#
# Table name: users
#
#  id                 :bigint           not null, primary key
#  email_address      :string           not null
#  email_confirmed_at :string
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

  describe "email normalization" do
    it "strips and downcases the email address" do
      user.email_address = "  Someone@Example.COM "

      expect(user.email_address).to eq("someone@example.com")
    end
  end
end
