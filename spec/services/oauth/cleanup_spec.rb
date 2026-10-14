require "rails_helper"

RSpec.describe Oauth::Cleanup, type: :model do
  let(:user) { create(:user) }

  def register(name, created_at: 2.days.ago)
    Doorkeeper::Application.create!(name:, confidential: false, created_at:,
      redirect_uri: "https://#{name}.example.com/cb")
  end

  def authorize(application, created_at: Time.current)
    Doorkeeper::AccessGrant.create!(application:, resource_owner_id: user.id, created_at:,
      expires_in: 10.minutes, redirect_uri: application.redirect_uri, scopes: "mcp")
  end

  def authorized(name)
    register(name).tap { |app| authorize(app).revoke }
  end

  def connect(application)
    OauthAccessToken.create!(application:, resource_owner_id: user.id, scopes: "mcp",
      expires_in: 1.hour, use_refresh_token: true)
  end

  it "deletes revoked tokens and tokens whose connection is past 90 days" do
    connect(authorized("claude")).revoke
    connect(authorized("chatgpt")).update!(connected_at: 91.days.ago)
    live = connect(authorized("cursor"))

    described_class.call

    expect(OauthAccessToken.all).to eq([ live ])
  end

  it "deletes codes that expired unused, keeping used ones as a record of the connection" do
    app = register("claude")
    used = authorize(app, created_at: 1.day.ago).tap(&:revoke)
    authorize(app, created_at: 11.minutes.ago)
    pending = authorize(app)

    described_class.call

    expect(Doorkeeper::AccessGrant.all).to contain_exactly(used, pending)
  end

  it "deletes clients over a day old that were never authorized" do
    connected = authorized("claude")
    fresh = register("fresh", created_at: 1.hour.ago)
    register("abandoned")

    described_class.call

    expect(Doorkeeper::Application.all).to contain_exactly(connected, fresh)
  end
end
