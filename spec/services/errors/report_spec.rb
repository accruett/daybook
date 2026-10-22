require "rails_helper"

RSpec.describe Errors::Report, type: :model do
  def raised(error_class = NoMethodError, message = "boom")
    raise error_class, message
  rescue => error
    error
  end

  it "stores the error and emails support" do
    expect {
      described_class.call(raised, source: "application.action_dispatch",
        context: { action: "entries#create" })
    }.to have_enqueued_mail(ErrorMailer, :reported)

    report = ErrorReport.last
    expect(report).to have_attributes(exception_class: "NoMethodError", occurrences: 1,
      source: "application.action_dispatch")
    expect(report.context).to eq("action" => "entries#create")
  end

  it "counts a repeat without emailing again within the hour" do
    error = raised
    described_class.call(error)

    expect { described_class.call(error) }.not_to have_enqueued_mail

    expect(ErrorReport.count).to eq(1)
    expect(ErrorReport.last.occurrences).to eq(2)
  end

  it "emails again once the hour has passed" do
    error = raised
    described_class.call(error)
    ErrorReport.last.update!(notified_at: 2.hours.ago)

    expect { described_class.call(error) }.to have_enqueued_mail(ErrorMailer, :reported)
  end

  it "keeps different errors apart" do
    described_class.call(raised(NoMethodError))
    described_class.call(raised(ArgumentError))

    expect(ErrorReport.count).to eq(2)
  end

  it "ignores errors Rails answers with a 4xx" do
    expect(described_class.call(raised(ActiveRecord::RecordNotFound))).to be_nil
    expect(described_class.call(raised(ActionController::InvalidAuthenticityToken))).to be_nil
    expect(ErrorReport.count).to eq(0)
  end

  it "ignores errors raised by mail delivery" do
    error = raised(Net::SMTPFatalError)
    error.set_backtrace([ "action_mailer/mail_delivery_job.rb:20:in 'perform'" ])

    expect(described_class.call(error)).to be_nil
  end

  it "keeps the message out of the record" do
    described_class.call(raised(NoMethodError, "Key (email)=(a@b.com) already exists"))

    expect(ErrorReport.last.attributes.values.join).not_to include("a@b.com")
  end

  it "ignores errors raised while delivering mail, however they are wrapped" do
    error = raised(Net::SMTPFatalError)
    error.set_backtrace([ "action_mailer/base.rb:1:in 'deliver_mail'" ])

    expect(described_class.call(error)).to be_nil
  end

  it "keeps errors raised in different gems apart" do
    first = raised
    first.set_backtrace([ "/gems/doorkeeper/app/models/a.rb:1:in 'x'" ])
    second = raised
    second.set_backtrace([ "/gems/doorkeeper/app/models/b.rb:1:in 'y'" ])
    described_class.call(first)
    described_class.call(second)

    expect(ErrorReport.count).to eq(2)
  end
end
