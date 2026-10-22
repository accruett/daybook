require "rails_helper"

RSpec.describe Errors::Subscriber, type: :model do
  let(:error) { RuntimeError.new("boom") }

  it "reports unhandled errors" do
    expect(Errors::Report).to receive(:call).with(error, source: "app", context: {})

    described_class.new.report(error, handled: false, severity: :error, context: {}, source: "app")
  end

  it "skips handled errors" do
    expect(Errors::Report).not_to receive(:call)

    described_class.new.report(error, handled: true, severity: :warning, context: {}, source: "app")
  end
end
