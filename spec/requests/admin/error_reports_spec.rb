require "rails_helper"

RSpec.describe "Admin error reports", type: :request do
  let(:admin) { create(:user, is_admin: true) }

  it "answers 404 to anyone who isn't the admin" do
    sign_in(create(:user))

    get admin_error_reports_path

    expect(response).to have_http_status(:not_found)
  end

  it "opens the admin panel on error reports, most recent first" do
    create(:error_report, exception_class: "KeyError",
      last_seen_at: Time.zone.local(2026, 10, 22, 12, 0))
    create(:error_report, exception_class: "NoMethodError", occurrences: 4,
      context: { "action" => "entries#create", "method" => "POST", "path" => "/entries" },
      first_seen_at: Time.zone.local(2026, 10, 20, 8, 30),
      last_seen_at: Time.zone.local(2026, 10, 23, 9, 5))
    sign_in(admin)

    get admin_root_path

    expect(response).to have_http_status(:ok)
    assert_select ".page-subtitle", /2 error reports/
    assert_select "tbody tr:nth-child(1)",
      text: %r{23 Oct, 09:05.*NoMethodError.*entries#create.*POST /entries.*4.*20 Oct, 08:30}m
    assert_select "tbody tr:nth-child(1) pre", /app\/models\/entry.rb:10/
    assert_select "tbody tr:nth-child(2) .badge", "KeyError"
  end

  it "says when there are no errors" do
    sign_in(admin)

    get admin_error_reports_path

    assert_select ".card-body", "No errors."
  end
end
