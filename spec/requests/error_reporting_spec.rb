require "rails_helper"

RSpec.describe "Error reporting", type: :request do
  let(:user) { create(:user) }
  let(:subscriber) { Errors::Subscriber.new }

  before do
    Rails.error.subscribe(subscriber)
    sign_in(user)
    allow(Trackers::Week).to receive(:call).and_raise(NoMethodError, "boom")
  end

  after { Rails.error.unsubscribe(subscriber) }

  it "logs an exception raised in a request and emails support" do
    expect {
      expect { get root_path }.to raise_error(NoMethodError)
    }.to have_enqueued_mail(ErrorMailer, :reported)

    expect(ErrorReport.last).to have_attributes(exception_class: "NoMethodError",
      source: "application.action_dispatch",
      context: a_hash_including("action" => "dashboard#show", "path" => "/"))
  end
end
