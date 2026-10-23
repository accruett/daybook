require "rails_helper"

RSpec.describe UsersMailer, type: :mailer do
  describe "#email_confirmation" do
    let(:user) { create(:user, :unconfirmed, name: "Asha Rao") }
    let(:mail) { described_class.email_confirmation(user) }

    it "is addressed to the user" do
      expect(mail.to).to eq([ user.email_address ])
      expect(mail.from).to eq([ "no-reply@accruett.com" ])
      expect(mail[:from].display_names).to eq([ "Daybook by Accruett" ])
      expect(mail.subject).to eq("Confirm your email for Daybook")
    end

    it "signs off as Daybook by Accruett in both parts" do
      expect(mail.html_part.body.decoded)
        .to include("by Accruett · Every day, accounted for.", "http://example.com/")
      expect(mail.text_part.body.decoded)
        .to include("Daybook by Accruett · Every day, accounted for.\nhttp://example.com/")
    end

    it "shows the branded header and a Confirm email button" do
      html = mail.html_part.body.decoded

      expect(html).to include(%(src="http://example.com/icon.png"), "by Accruett")
      expect(html).to match(
        %r{<a class="button" href="http://example.com/confirmations/[^"]+">Confirm email</a>}
      )
      expect(html).to include("Button not working?")
    end

    it "links to a working confirmation URL in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        token = part.body.decoded[%r{/confirmations/([^"\s]+)}, 1]

        expect(User.find_by_token_for(:email_confirmation, token)).to eq(user)
      end
    end
  end

  describe "#account_deleted" do
    let(:mail) { described_class.account_deleted("Asha Rao", "asha@example.com") }

    it "is addressed to the deleted account's email" do
      expect(mail.to).to eq([ "asha@example.com" ])
      expect(mail.subject).to eq("Your Daybook account was deleted")
    end

    it "greets by name and points to support in both parts" do
      [ mail.html_part, mail.text_part ].each do |part|
        expect(part.body.decoded).to include("Hi Asha Rao,", "support@accruett.com")
      end
    end
  end

  describe "#account_deleted_for_support" do
    let(:mail) do
      described_class.account_deleted_for_support(42, Time.zone.local(2026, 10, 22, 10, 0))
    end

    it "goes to support with the account id" do
      expect(mail.to).to eq([ "support@accruett.com" ])
      expect(mail.subject).to eq("[Daybook] Account 42 deleted")
    end

    it "says when and how to delete it again after a restore" do
      expect(mail.body.encoded)
        .to include("October 22, 2026", %(User.find_by(id: 42)&.destroy!))
    end
  end

  describe "#sign_up_limit_reached_for_support" do
    let(:mail) do
      described_class.sign_up_limit_reached_for_support("203.0.113.7",
        Time.zone.local(2026, 10, 23, 10, 0))
    end

    it "goes to support with the address and day" do
      expect(mail.to).to eq([ "support@accruett.com" ])
      expect(mail.subject).to eq("[Daybook] Sign-up limit reached for 203.0.113.7")
      expect(mail.body.encoded)
        .to include("203.0.113.7 tried to create more than 3 accounts", "October 23, 2026")
    end
  end
end
