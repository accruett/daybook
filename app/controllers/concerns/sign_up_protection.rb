module SignUpProtection
  extend ActiveSupport::Concern

  SIGN_UPS_PER_IP = 3

  included do
    before_action :verify_turnstile, :check_sign_up_limit, only: :create
  end

  private
    def verify_turnstile
      token = params["cf-turnstile-response"]
      return if Turnstile::Verify.call(token:, ip: request.remote_ip)

      render_refused "Please confirm you're not a robot."
    end

    def check_sign_up_limit
      return if cache_store.read_counter(sign_ups_key).to_i < SIGN_UPS_PER_IP

      if cache_store.increment(sign_ups_key, 1, expires_in: 1.day) == SIGN_UPS_PER_IP + 1
        UsersMailer.sign_up_limit_reached_for_support(request.remote_ip, Time.current)
          .deliver_later
      end
      render_refused "Too many accounts were created from this network today. " \
        "Try again tomorrow."
    end

    def count_sign_up
      cache_store.increment(sign_ups_key, 1, expires_in: 1.day)
    end

    def sign_ups_key
      "sign-ups:#{request.remote_ip}"
    end
end
