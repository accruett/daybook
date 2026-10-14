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
      @user.update(name: @name)
      @user
    end
  end
end
