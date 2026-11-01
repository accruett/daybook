class BackfillGettingStartedOnUsers < ActiveRecord::Migration[8.1]
  def up
    safety_assured do
      execute "UPDATE users SET getting_started = jsonb_build_object('skipped_at', now())"
    end
  end

  def down
    safety_assured { execute "UPDATE users SET getting_started = '{}'" }
  end
end
