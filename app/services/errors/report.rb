module Errors
  class Report
    MAILER_FRAME = "action_mailer/"

    def self.call(error, source: nil, context: {})
      return if ignored?(error)

      report = ErrorReport.create_or_find_by!(fingerprint: fingerprint(error)) do |new_report|
        new_report.exception_class = error.class.name
        new_report.backtrace = error.backtrace.to_a.first(15).join("\n")
        new_report.source = source
        new_report.context = context.slice(:action, :method, :path, :request_id)
        new_report.first_seen_at = new_report.last_seen_at = Time.current
        new_report.occurrences = 0
      end

      notify = report.with_lock do
        report.occurrences += 1
        report.last_seen_at = Time.current
        report.notified_at = Time.current if report.notify?
        report.save!
        report.saved_change_to_notified_at?
      end
      ErrorMailer.reported(report).deliver_later if notify
      report
    end

    def self.ignored?(error)
      status = ActionDispatch::ExceptionWrapper.status_code_for_exception(error.class.name)
      status != 500 || error.backtrace.to_a.any? { |line| line.include?(MAILER_FRAME) }
    end

    def self.fingerprint(error)
      app_line = error.backtrace.to_a.find { |line| line.start_with?("#{Rails.root}/app/") }
      app_line ||= error.backtrace.to_a.first
      Digest::SHA256.hexdigest([ error.class.name, app_line ].join("|"))
    end
  end
end
