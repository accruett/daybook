# == Schema Information
#
# Table name: oauth_access_tokens
#
#  id                     :bigint           not null, primary key
#  connected_at           :datetime         not null
#  expires_in             :integer
#  previous_refresh_token :string           default(""), not null
#  refresh_token          :string
#  revoked_at             :datetime
#  scopes                 :string
#  token                  :string           not null
#  created_at             :datetime         not null
#  application_id         :bigint           not null
#  resource_owner_id      :bigint           not null
#
# Indexes
#
#  index_oauth_access_tokens_on_application_id     (application_id)
#  index_oauth_access_tokens_on_refresh_token      (refresh_token) UNIQUE
#  index_oauth_access_tokens_on_resource_owner_id  (resource_owner_id)
#  index_oauth_access_tokens_on_token              (token) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (application_id => oauth_applications.id)
#  fk_rails_...  (resource_owner_id => users.id)
#
class OauthAccessToken < Doorkeeper::AccessToken
  CONNECTION_LIFETIME = 90.days
  CONNECTION_EXPIRED_MESSAGE =
    "This connection to Daybook expired after 90 days. Sign in again to reconnect."

  belongs_to :user, foreign_key: :resource_owner_id

  before_create :carry_over_connected_at, if: :previous_refresh_token?
  after_create :revoke_earlier_connections, unless: :previous_refresh_token?

  scope :connection_expired, -> { where(connected_at: ...CONNECTION_LIFETIME.ago) }

  def connection_expired?
    connected_at < CONNECTION_LIFETIME.ago
  end

  private
    def carry_over_connected_at
      self.connected_at = self.class.find_by!(refresh_token: previous_refresh_token).connected_at
    end

    def revoke_earlier_connections
      self.class.where(resource_owner_id:, application_id:, revoked_at: nil).where.not(id:)
        .update_all(revoked_at: Time.current)
    end
end
