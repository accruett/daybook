module Accounts
  class DeleteAbandoned
    def self.call
      inactive = User.no_email.where(last_active_at: ...6.months.ago)
      unfinished = User.no_email.where(recovery_codes_saved_at: nil, created_at: ...1.day.ago)
      inactive.or(unfinished).destroy_all
    end
  end
end
