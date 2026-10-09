require "rails_helper"

RSpec.describe Trackers::Subscribe, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) { create(:tracker) }

  it "switches a tracker on, starting today" do
    subscription = nil

    expect { subscription = described_class.call(user: user, tracker: tracker) }
      .to change(TrackerSubscription, :count).by(1)
    expect(subscription).to have_attributes(user: user, tracker: tracker, active: true,
      started_on: Date.current)
  end

  it "switches an inactive subscription back on, restarting it today" do
    existing = create(:tracker_subscription, :inactive, user: user, tracker: tracker,
      started_on: 10.days.ago.to_date)

    expect { described_class.call(user: user, tracker: tracker) }
      .not_to change(TrackerSubscription, :count)
    expect(existing.reload).to have_attributes(active: true, started_on: Date.current)
  end

  it "keeps the start date of a tracker that is already on" do
    existing = create(:tracker_subscription, user: user, tracker: tracker,
      started_on: 10.days.ago.to_date)

    expect { described_class.call(user: user, tracker: tracker) }
      .not_to change(TrackerSubscription, :count)
    expect(existing.reload.started_on).to eq(10.days.ago.to_date)
  end

  context "when a concurrent request creates the subscription first" do
    let!(:existing) do
      create(:tracker_subscription, :inactive, user: user, tracker: tracker,
        started_on: 10.days.ago.to_date)
    end

    # Simulates losing the race: the lookup misses the row the other request just inserted.
    before do
      service = described_class.new(user: user, tracker: tracker)
      calls = 0
      allow(service).to receive(:find).and_wrap_original do |original|
        (calls += 1) == 1 ? nil : original.call
      end
      allow(described_class).to receive(:new).and_return(service)
    end

    it "switches that subscription on instead of failing" do
      subscription = described_class.call(user: user, tracker: tracker)

      expect(subscription).to eq(existing)
      expect(existing.reload).to have_attributes(active: true, started_on: Date.current)
    end

    it "works inside a transaction the caller has open" do
      TrackerSubscription.transaction do
        described_class.call(user: user, tracker: tracker)
        expect(TrackerSubscription.count).to eq(1)
      end

      expect(existing.reload).to be_active
    end

    context "when only the unique index catches it" do
      before { allow_any_instance_of(TrackerSubscription).to receive(:valid?).and_return(true) }

      it "switches that subscription on without aborting the open transaction" do
        TrackerSubscription.transaction do
          expect(described_class.call(user: user, tracker: tracker)).to eq(existing)
        end

        expect(existing.reload).to have_attributes(active: true, started_on: Date.current)
      end
    end
  end
end
