require "rails_helper"

RSpec.describe PasswordsMailer, type: :mailer do
  describe "#reset" do
    let(:user) { create(:user) }
    let(:mail) { described_class.reset(user) }

    it "is sent from Daybook to the user" do
      expect(mail.from).to eq([ "no-reply@accruett.com" ])
      expect(mail.to).to eq([ user.email_address ])
      expect(mail.subject).to eq("Reset your password")
    end

    it "has a Reset password button with the link written out below it" do
      html = mail.html_part.body.decoded

      expect(html).to match(
        %r{<a class="button" href="http://example.com/passwords/[^"]+/edit">Reset password</a>}
      )
      expect(html).to include("Button not working?")
    end

    it "links to a working password reset URL in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        token = part.body.decoded[%r{/passwords/([^/"\s]+)/edit}, 1]

        expect(User.find_by_password_reset_token(token)).to eq(user)
      end
    end
  end
end
