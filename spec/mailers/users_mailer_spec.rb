require "rails_helper"

RSpec.describe UsersMailer, type: :mailer do
  describe "#email_confirmation" do
    let(:user) { create(:user, :unconfirmed, name: "Asha Rao") }
    let(:mail) { described_class.email_confirmation(user) }

    it "is addressed to the user" do
      expect(mail.to).to eq([ user.email_address ])
      expect(mail.from).to eq([ "no-reply@accruett.com" ])
      expect(mail.subject).to eq("Confirm your email for Daybook")
    end

    it "links to a working confirmation URL in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        token = part.body.decoded[%r{/confirmations/([^"\s]+)}, 1]

        expect(User.find_by_token_for(:email_confirmation, token)).to eq(user)
      end
    end
  end
end
