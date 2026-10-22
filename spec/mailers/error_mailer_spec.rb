require "rails_helper"

RSpec.describe ErrorMailer, type: :mailer do
  let(:report) { create(:error_report, occurrences: 3) }
  let(:mail) { described_class.reported(report) }

  it "goes to support with the error in the subject" do
    expect(mail.to).to eq([ "support@accruett.com" ])
    expect(mail.subject).to eq("[Daybook] NoMethodError in entries#create (3×)")
  end

  it "shows the backtrace and context" do
    body = mail.body.encoded

    expect(body).to include("app/models/entry.rb:10",
      "entries#create")
  end
end
