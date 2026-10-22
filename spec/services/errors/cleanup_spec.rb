require "rails_helper"

RSpec.describe Errors::Cleanup, type: :model do
  it "deletes reports not seen for 30 days and keeps the rest" do
    create(:error_report, last_seen_at: 31.days.ago)
    recent = create(:error_report, last_seen_at: 29.days.ago)

    described_class.call

    expect(ErrorReport.all).to eq([ recent ])
  end
end
