module Oauth
  class NotifyExpiringConnections
    def self.call
      new.call
    end

    def call
      lifetime = OauthAccessToken::CONNECTION_LIFETIME
      tokens = OauthAccessToken.includes(:user, :application).where(revoked_at: nil,
        connected_at: (1.day.from_now - lifetime)...(2.days.from_now - lifetime))
        .joins(:user).merge(User.with_email)

      tokens.uniq { |token| [ token.user, token.application ] }.each do |token|
        OauthMailer.connection_expiring(token.user, token.application).deliver_later
      end
    end
  end
end
