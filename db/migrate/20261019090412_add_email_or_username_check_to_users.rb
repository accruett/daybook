class AddEmailOrUsernameCheckToUsers < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :users, "num_nonnulls(email_address, username) = 1",
      name: "users_email_or_username", validate: false
  end
end
