require "rails_helper"

RSpec.describe Oauth::NotifyExpiringConnections, type: :model do
  let(:user) { create(:user) }
  let(:claude) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end

  def connect(connected_at:, owner: user, **attributes)
    OauthAccessToken.create!(application: claude, resource_owner_id: owner.id, scopes: "mcp",
      expires_in: 1.hour, use_refresh_token: true, connected_at:, **attributes)
  end

  it "emails once per connection that expires tomorrow, even mid-refresh" do
    first = connect(connected_at: 88.days.ago - 12.hours)
    connect(connected_at: first.connected_at, previous_refresh_token: first.refresh_token)

    expect { described_class.call }
      .to have_enqueued_mail(OauthMailer, :connection_expiring).with(user, claude).once
  end

  it "skips connections that expire later or today, and disconnected ones" do
    connect(connected_at: 80.days.ago, owner: create(:user))
    connect(connected_at: 89.days.ago - 12.hours, owner: create(:user))
    connect(connected_at: 88.days.ago - 12.hours, owner: create(:user)).revoke

    expect { described_class.call }.not_to have_enqueued_mail(OauthMailer, :connection_expiring)
  end

  it "skips no-email accounts, which see the expiry on Connected apps" do
    connect(connected_at: 88.days.ago - 12.hours, owner: create(:user, :no_email))

    expect { described_class.call }.not_to have_enqueued_mail(OauthMailer, :connection_expiring)
  end
end
