class SkipNotificationsStepForExistingUsers < ActiveRecord::Migration[8.1]
  def up
    safety_assured do
      execute <<~SQL
        UPDATE users
        SET getting_started = jsonb_set(getting_started, '{skipped_steps}',
          COALESCE(getting_started->'skipped_steps', '[]'::jsonb) || '["notifications"]'::jsonb)
      SQL
    end
  end

  def down
    safety_assured do
      execute <<~SQL
        UPDATE users
        SET getting_started = jsonb_set(getting_started, '{skipped_steps}',
          (getting_started->'skipped_steps') - 'notifications')
        WHERE getting_started ? 'skipped_steps'
      SQL
    end
  end
end
