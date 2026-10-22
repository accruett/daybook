module Errors
  class Cleanup
    def self.call
      ErrorReport.stale.delete_all
    end
  end
end
