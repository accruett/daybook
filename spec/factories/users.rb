# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  ai_provider        :string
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
FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
    sequence(:email_address) { |n| "user#{n}@example.com" }
    password { "password" }
    email_confirmed_at { Time.current }

    trait :unconfirmed do
      email_confirmed_at { nil }
    end
  end
end
