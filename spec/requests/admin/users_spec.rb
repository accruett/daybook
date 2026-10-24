require "rails_helper"

RSpec.describe "Admin users", type: :request do
  let(:admin) { create(:user, is_admin: true) }

  it "sends guests to sign in" do
    get admin_users_path

    expect(response).to redirect_to(new_session_path)
  end

  it "answers 404 to anyone who isn't the admin" do
    sign_in(create(:user))

    get admin_root_path

    expect(response).to have_http_status(:not_found)
  end

  it "lists every account, newest first, with its provider and last activity" do
    create(:user, email_address: "old@example.com", created_at: 2.days.ago)
    create(:user, :no_email, username: "brave-heron-0193", ai_provider: "gemini",
      last_active_at: Time.zone.local(2026, 10, 20, 9))
    sign_in(admin)

    get admin_users_path

    expect(response).to have_http_status(:ok)
    assert_select "tbody tr", 3
    assert_select "tbody tr:nth-child(1)", text: /#{admin.email_address}.*Admin/m
    assert_select "tbody tr:nth-child(2)", text: /brave-heron-0193.*No email.*Gemini.*20 Oct 2026/m
    assert_select "tbody tr:nth-child(3)", text: /old@example.com.*Off.*—/m
  end

  it "pages 50 accounts at a time, in a stable order" do
    oldest = create_list(:user, 50, created_at: 1.day.ago).first
    sign_in(admin)

    get admin_users_path(page: 2)

    assert_select "tbody tr", 1
    assert_select "tbody tr", text: /#{oldest.email_address}/
    assert_select ".pager-label", "Page 2 of 2"
  end

  it "shows the admin an Admin button in the navbar" do
    sign_in(admin)

    get root_path

    assert_select "nav.app-nav a[href='#{admin_root_path}']", 1
  end

  it "doesn't show the Admin button to anyone else" do
    sign_in(create(:user))

    get root_path

    assert_select "a[href='#{admin_root_path}']", 0
  end
end
