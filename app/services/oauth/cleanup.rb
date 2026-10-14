module Oauth
  class Cleanup
    def self.call
      new.call
    end

    def call
      OauthAccessToken.where.not(revoked_at: nil).delete_all
      OauthAccessToken.connection_expired.delete_all
      code_lifetime = Doorkeeper.config.authorization_code_expires_in.seconds
      Doorkeeper::AccessGrant.where(revoked_at: nil, created_at: ...code_lifetime.ago).delete_all
      Doorkeeper::Application.where(created_at: ...1.day.ago).where.missing(:access_grants)
        .delete_all
    end
  end
end
