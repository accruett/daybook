require 'rails_helper'

# == Schema Information
#
# Table name: users
#
#  id                 :bigint           not null, primary key
#  email_address      :string           not null
#  email_confirmed_at :string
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
  pending "add some examples to (or delete) #{__FILE__}"
end
