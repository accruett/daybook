module Turnstile
  class Verify
    URL = URI("https://challenges.cloudflare.com/turnstile/v0/siteverify")
    FAILURES = [ Timeout::Error, IOError, SocketError, SystemCallError, OpenSSL::SSL::SSLError,
      Net::HTTPBadResponse, JSON::ParserError ].freeze

    def self.call(token:, ip:)
      new(token:, ip:).call
    end

    def initialize(token:, ip:)
      @token = token
      @ip = ip
    end

    def call
      return false if @token.blank?

      response = Net::HTTP.start(URL.host, URL.port, use_ssl: true, open_timeout: 5,
        read_timeout: 5) do |http|
        http.post(URL.path, URI.encode_www_form(secret:, response: @token, remoteip: @ip))
      end
      return true unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)["success"] == true
    rescue *FAILURES
      true
    end

    private
      def secret
        Rails.configuration.x.turnstile[:secret_key]
      end
  end
end
