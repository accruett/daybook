require "rails_helper"

RSpec.describe "Admin failed jobs", type: :request do
  let(:admin) { create(:user, is_admin: true) }

  it "answers 404 to anyone who isn't the admin" do
    sign_in(create(:user))

    get admin_failed_jobs_path

    expect(response).to have_http_status(:not_found)
  end

  it "lists failed jobs with their error" do
    allow(Admin::FailedJobs).to receive(:call).and_return(
      count: 1,
      jobs: [ { name: "UsersMailer#email_confirmation", error: "Net::SMTPAuthenticationError",
                message: "535 Authentication Credentials Invalid",
                failed_at: Time.zone.local(2026, 10, 23, 9, 5) } ]
    )
    sign_in(admin)

    get admin_failed_jobs_path

    expect(response).to have_http_status(:ok)
    assert_select ".page-subtitle", /1 failed job/
    assert_select "tbody tr", text: /23 Oct, 09:05.*UsersMailer#email_confirmation/m
    assert_select "tbody tr .badge", "Net::SMTPAuthenticationError"
    assert_select "tbody tr", text: /535 Authentication Credentials Invalid/
  end

  it "says when nothing has failed" do
    allow(Admin::FailedJobs).to receive(:call).and_return(count: 0, jobs: [])
    sign_in(admin)

    get admin_failed_jobs_path

    assert_select ".card-body", "No failed jobs."
  end
end
