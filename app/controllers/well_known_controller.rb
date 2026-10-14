class WellKnownController < ActionController::API
  def oauth_authorization_server
    render json: {
      issuer: request.base_url,
      authorization_endpoint: oauth_authorization_url,
      token_endpoint: oauth_token_url,
      registration_endpoint: oauth_registration_url,
      revocation_endpoint: oauth_revoke_url,
      response_types_supported: [ "code" ],
      grant_types_supported: [ "authorization_code", "refresh_token" ],
      code_challenge_methods_supported: [ "S256" ],
      token_endpoint_auth_methods_supported: [ "none" ],
      scopes_supported: [ "mcp" ],
      op_policy_uri: privacy_url,
      op_tos_uri: terms_url
    }
  end

  def oauth_protected_resource
    render json: {
      resource: "#{request.base_url}/mcp",
      resource_name: "Daybook by Accruett",
      authorization_servers: [ request.base_url ],
      scopes_supported: [ "mcp" ],
      bearer_methods_supported: [ "header" ]
    }
  end
end
