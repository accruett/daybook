require "rails_helper"

RSpec.describe "Announcements", type: :request do
  let(:user) { create(:user) }

  it "shows live announcements under the navbar, with their links" do
    create(:announcement, title: "New: Finance",
      body: %(Track your money on the <a href="/finance">Finance page</a>.))
    sign_in(user)

    get root_path

    assert_select ".alert[data-controller=announcement]" do
      assert_select ".fw-bold", text: "New: Finance"
      assert_select "a[href='/finance']", text: "Finance page"
      assert_select "button.btn-close[data-action='announcement#dismiss']"
    end
  end

  it "strips anything but links from the body" do
    create(:announcement, body: %(<script>alert(1)</script><b>Bold</b>))
    sign_in(user)

    get root_path

    assert_select ".alert script", count: 0
    assert_select ".alert b", count: 0
  end

  it "hides announcements that haven't started or have ended" do
    create(:announcement, title: "Ended", starts_at: 2.days.ago, ends_at: 1.day.ago)
    create(:announcement, title: "Upcoming", starts_at: 1.day.from_now,
      ends_at: 2.days.from_now)
    sign_in(user)

    get root_path

    assert_select ".alert[data-controller=announcement]", count: 0
  end

  it "hides announcements dismissed in the cookie" do
    dismissed = create(:announcement, title: "Dismissed")
    other_dismissed = create(:announcement, title: "Also dismissed")
    create(:announcement, title: "Still here")
    sign_in(user)
    cookies[:dismissed_announcements] = "#{dismissed.id},#{other_dismissed.id}"

    get root_path

    assert_select ".alert[data-controller=announcement] .fw-bold", count: 1, text: "Still here"
  end

  it "doesn't show them to guests" do
    create(:announcement, title: "Members only")

    get root_path

    expect(response.body).not_to include("Members only")
  end
end
