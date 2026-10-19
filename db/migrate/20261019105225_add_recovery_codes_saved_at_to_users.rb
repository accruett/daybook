class AddRecoveryCodesSavedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :recovery_codes_saved_at, :datetime
  end
end
