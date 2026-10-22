module ErrorContext
  extend ActiveSupport::Concern

  included do
    prepend_before_action :set_error_context
  end

  private
    def set_error_context
      Rails.error.set_context(action: "#{controller_path}##{action_name}", method: request.method,
        path: request.path, request_id: request.request_id)
    end
end
