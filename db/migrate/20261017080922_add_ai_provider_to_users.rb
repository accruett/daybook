class AddAiProviderToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :ai_provider, :string
  end
end
