# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  ai_provider             :string
#  email_address           :string
#  email_confirmed_at      :datetime
#  getting_started         :jsonb            not null
#  is_admin                :boolean          default(FALSE)
#  last_active_at          :datetime
#  name                    :string           not null
#  password_digest         :string           not null
#  recovery_codes_saved_at :datetime
#  reminders_on            :boolean          default(FALSE), not null
#  username                :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
# Indexes
#
#  index_users_on_email_address   (email_address) UNIQUE
#  index_users_on_last_active_at  (last_active_at)
#  index_users_on_username        (username) UNIQUE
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

    trait :no_email do
      email_address { nil }
      sequence(:username) { |n| format("calm-otter-%04d", n) }
      name { username }
      email_confirmed_at { nil }
      no_email_warning { "1" }
      recovery_codes_saved_at { Time.current }
    end
  end
end
