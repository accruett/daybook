RubyLLM.configure do |config|
  config.anthropic_api_key = Rails.application.credentials.dig(:anthropic, :api_key)
  config.openai_api_key = Rails.application.credentials.dig(:openai, :api_key)
  config.gemini_api_key = Rails.application.credentials.dig(:gemini, :api_key)
  config.request_timeout = 30
  config.max_retries = 1
end
