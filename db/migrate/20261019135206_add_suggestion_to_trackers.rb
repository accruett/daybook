class AddSuggestionToTrackers < ActiveRecord::Migration[8.1]
  def change
    add_column :trackers, :suggestion, :string
  end
end
