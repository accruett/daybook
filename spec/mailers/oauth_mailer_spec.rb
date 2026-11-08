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

    it "keeps punctuation readable in the text part" do
      user.update!(name: "Asha O'Brien")
      claude.update!(name: "Claude & Co")

      expect(mail.text_part.body.decoded).to include("Hi Asha O'Brien", "Claude & Co has been")
    end

    it "has a See connected apps button" do
      expect(mail.html_part.body.decoded).to include(
        %(<a class="button" href="http://example.com/settings/connected_apps">) +
          "See connected apps</a>"
      )
    end

    it "says the app will ask to sign in again and links to Connected apps in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        expect(part.body.decoded).to include("Hi Asha Rao", "expires tomorrow",
          "sign in again", "/settings/connected_apps")
      end
    end
  end
end
