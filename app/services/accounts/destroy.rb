module Accounts
  class Destroy
    def self.call(user:, password:)
      new(user:, password:).call
    end

    def initialize(user:, password:)
      @user = user
      @password = password.to_s
    end

    def call
      if @user.authenticate(@password)
        User.transaction do
          @user.agent_requests.update_all(message: nil, reply: nil, transcript: nil, error: nil)
          @user.destroy!
        end
        if @user.email_address.present?
          UsersMailer.account_deleted(@user.name, @user.email_address).deliver_later
        end
      else
        @user.errors.add(:current_password, "is incorrect")
      end

      @user
    end
  end
end
