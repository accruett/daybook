module Admin
  class FailedJobs
    LIMIT = 50

    def self.call
      failures = SolidQueue::FailedExecution.includes(:job).order(created_at: :desc).limit(LIMIT)

      {
        count: SolidQueue::FailedExecution.count,
        jobs: failures.map { |failure| job(failure) }
      }
    end

    def self.job(failure)
      {
        name: name(failure.job),
        error: failure.exception_class,
        message: failure.message,
        failed_at: failure.created_at
      }
    end

    def self.name(job)
      if job.class_name == "MailDeliveryJob"
        mailer, method = job.arguments["arguments"]
        "#{mailer}##{method}"
      else
        job.class_name
      end
    end
  end
end
