class ErrorMailer < ApplicationMailer
  SUPPORT = "support@accruett.com"

  def reported(error_report)
    @error_report = error_report
    where = error_report.context["action"] || error_report.source || "unknown"
    mail subject: "[Daybook] #{error_report.exception_class} in #{where} " \
      "(#{error_report.occurrences}×)", to: SUPPORT
  end
end
