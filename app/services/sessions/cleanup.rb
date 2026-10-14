module Sessions
  class Cleanup
    def self.call
      Session.unused.delete_all
    end
  end
end
