module Admin
  class FailedJobsController < AdminController
    def index
      @result = Admin::FailedJobs.call
    end
  end
end
