class ValidateEntriesSourceValid < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :entries, name: "entries_source_valid"
  end
end
