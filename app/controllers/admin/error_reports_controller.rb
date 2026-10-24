module Admin
  class ErrorReportsController < AdminController
    def index
      @reports = ErrorReport.order(last_seen_at: :desc)
    end
  end
end
