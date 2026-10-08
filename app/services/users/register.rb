module Users
  class Register
    def self.call(attributes)
      new(attributes).call
    end

    def initialize(attributes)
      @attributes = attributes
    end

    def call
      user = User.new(@attributes)
      UsersMailer.email_confirmation(user).deliver_later if user.save
      user
    rescue ActiveRecord::RecordNotUnique
      user.errors.add(:email_address, :taken)
      user
    end
  end
end
