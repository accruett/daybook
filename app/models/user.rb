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
class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :name, presence: true, length: { maximum: 100 }
  validates :email_address, presence: true, uniqueness: true,
    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password, :password_confirmation, presence: true, on: :password_reset

  validate :validate_only_one_admin

  private

  def validate_only_one_admin
    if User.where(is_admin: true).exists?
      errors.add(:base, "Can not add new admin user")
    end
  end
end
