Rails.application.config.x.turnstile =
  if Rails.env.production?
    {
      site_key: Rails.application.credentials.dig(:turnstile, :site_key),
      secret_key: Rails.application.credentials.dig(:turnstile, :secret_key)
    }
  else
    { site_key: "1x00000000000000000000AA", secret_key: "1x0000000000000000000000000000000AA" }
  end
