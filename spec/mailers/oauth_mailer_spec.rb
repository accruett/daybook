require "rails_helper"

RSpec.describe OauthMailer, type: :mailer do
  describe "#connection_expiring" do
    let(:user) { create(:user, name: "Asha Rao") }
    let(:claude) do
      Doorkeeper::Application.create!(name: "Claude", confidential: false,
        redirect_uri: "https://claude.ai/api/mcp/auth_callback")
    end
    let(:mail) { described_class.connection_expiring(user, claude) }

    it "is addressed to the user" do
      expect(mail.to).to eq([ user.email_address ])
      expect(mail.from).to eq([ "no-reply@accruett.com" ])
      expect(mail.subject).to eq("Your Claude connection to Daybook expires tomorrow")
    end

    it "has a See connected apps button" do
      expect(mail.html_part.body.decoded).to include(
        %(<a class="button" href="http://example.com/oauth/authorized_applications">) +
          "See connected apps</a>"
      )
    end

    it "says the app will ask to sign in again and links to Connected apps in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        expect(part.body.decoded).to include("Hi Asha Rao", "expires tomorrow",
          "sign in again", "/oauth/authorized_applications")
      end
    end
  end
end
