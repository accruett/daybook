class AddConnectedAtToOauthAccessTokens < ActiveRecord::Migration[8.1]
  def change
    safety_assured do
      add_column :oauth_access_tokens, :connected_at, :datetime, null: false,
        default: -> { "CURRENT_TIMESTAMP" }
    end
  end
end
