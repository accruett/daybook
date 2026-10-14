Doorkeeper.configure do
  orm :active_record
  access_token_class "OauthAccessToken"
  base_controller "ApplicationController"

  resource_owner_authenticator { Current.user }

  grant_flows %w[ authorization_code ]
  use_refresh_token
  revoke_previous_authorization_code_token
  force_pkce
  pkce_code_challenge_methods %w[ S256 ]

  hash_token_secrets
  access_token_expires_in 1.hour
  access_token_methods :from_bearer_authorization

  default_scopes :mcp
  force_ssl_in_redirect_uri { |uri| %w[ localhost 127.0.0.1 ::1 ].exclude?(uri.hostname) }
end

Rails.application.config.to_prepare do
  Doorkeeper::AuthorizationsController.layout "auth"
end
