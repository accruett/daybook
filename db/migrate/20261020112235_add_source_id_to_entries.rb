class AddSourceIdToEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :entries, :source_id, :bigint
  end
end
