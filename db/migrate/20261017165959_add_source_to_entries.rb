class AddSourceToEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :entries, :source, :string, null: false, default: "web"
    add_check_constraint :entries, "source IN ('web', 'mcp', 'agent')",
      name: "entries_source_valid", validate: false
  end
end
