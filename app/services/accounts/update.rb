module Accounts
  class Update
    def self.call(user:, name:)
      new(user:, name:).call
    end

    def initialize(user:, name:)
      @user = user
      @name = name
    end

    def call
      if @user.username?
        @user.errors.add(:name, "can't be changed on a no-email account")
      else
        @user.update(name: @name)
      end
      @user
    end
  end
end
