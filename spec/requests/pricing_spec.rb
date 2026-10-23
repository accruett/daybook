require "rails_helper"

RSpec.describe "Pricing", type: :request do
  it "shows the free plan and the coming-soon paid plan to guests" do
    get pricing_path

    expect(response).to have_http_status(:ok)
    assert_select "meta[name=daybook-layout][content=marketing]"
    assert_select "h1", "Free today. A paid plan is on the way."
    assert_select "article h2", "Free"
    assert_select "article h2", "Plus"
    expect(response.body).to include("₹0", "₹50", "Coming soon",
      "#{User::FREE_MONTHLY_AGENT_CREDITS} credits a month")
    assert_select "main a.btn[href=?]", new_registration_path, text: "Create an account"
    assert_select "main button[disabled]", text: "Coming soon"
  end

  it "explains supporting Daybook in a popover" do
    get pricing_path

    assert_select "button[data-controller=popover][aria-label=?]", "About supporting Daybook"
  end

  it "sends signed-in users into the app" do
    sign_in(create(:user))

    get pricing_path

    assert_select "main a.btn[href=?]", root_path, text: "Open Daybook"
    assert_select "header .dropdown-menu a[href=?]", new_registration_path, count: 0
  end

  it "is linked from the marketing header, its phone menu and the footer" do
    get root_path

    assert_select "header nav > a[href=?]", pricing_path, text: "Pricing"
    assert_select "header .dropdown-menu a[href=?]", pricing_path
    assert_select "header .dropdown-menu a[href=?]", new_registration_path
    assert_select "header button[aria-label=Menu] .bi-list"
    assert_select "footer a[href=?]", pricing_path
  end
end
