class ValidateEmailOrUsernameCheckOnUsers < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :users, name: "users_email_or_username"
  end
end
