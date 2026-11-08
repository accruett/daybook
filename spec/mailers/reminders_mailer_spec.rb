require "rails_helper"

RSpec.describe RemindersMailer, type: :mailer do
  describe "#due" do
    let(:user) { create(:user, name: "Asha Rao") }
    let(:reminders) do
      [ { name: "Reading", text: "Did you read today?", section: "habit" },
        { name: "Expense", text: "What did you spend today?", section: "finance" } ]
    end
    let(:mail) { described_class.due(user, reminders) }

    it "is addressed to the user and names the trackers" do
      expect(mail.to).to eq([ user.email_address ])
      expect(mail.subject).to eq("Time to log: Reading, Expense")
    end

    it "names a tracker with several reminders once in the subject" do
      twice = [ reminders.first, reminders.first ]

      expect(described_class.due(user, twice).subject).to eq("Time to log: Reading")
    end

    it "lists the reminders and an unsubscribe link in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        expect(part.body.decoded).to include("Hi Asha Rao", "Did you read today?",
          "What did you spend today?", "/settings/notifications/unsubscribe?token=")
      end
    end

    it "keeps punctuation readable in the text part" do
      user.update!(name: "Asha O'Brien & Co")
      reminders.first[:text] = "What's next?"

      expect(mail.text_part.body.decoded).to include("Hi Asha O'Brien & Co", "What's next?")
    end

    it "links each tracker to its section" do
      body = mail.html_part.body.decoded

      expect(body).to include(%(<a href="http://example.com/">Reading</a>))
      expect(body).to include(%(<a href="http://example.com/finance">Expense</a>))
    end

    it "has one-click unsubscribe headers with a token that finds the user" do
      url = mail["List-Unsubscribe"].value[1..-2]
      token = Rack::Utils.parse_query(URI(url).query)["token"]

      expect(mail["List-Unsubscribe-Post"].value).to eq("List-Unsubscribe=One-Click")
      expect(User.find_by_token_for(:reminders_unsubscribe, token)).to eq(user)
    end
  end
end
