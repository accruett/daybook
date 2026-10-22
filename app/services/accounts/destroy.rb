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
        @user.destroy!
        UsersMailer.account_deleted_for_support(@user.id, Time.current).deliver_later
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
