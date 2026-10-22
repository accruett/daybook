class ApplicationController < ActionController::Base
  include Authentication
  include ErrorContext
  # Only allow modern browsers supporting webp images, web push, badges, import maps,
  # CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :require_saved_recovery_codes

  private
    def require_saved_recovery_codes
      if authenticated? && Current.user.username? && Current.user.recovery_codes_saved_at.nil?
        redirect_to no_email_recovery_codes_path
      end
    end

    def refresh_page(notice: nil, alert: nil)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.append("toasts", partial: "shared/toast",
              locals: { type: alert ? :alert : :notice, message: alert || notice }),
            turbo_stream.refresh(request_id: nil)
          ]
        end
        format.html { redirect_to root_path, notice:, alert: }
      end
    end
end
