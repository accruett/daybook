require "rails_helper"

RSpec.describe "Privacy policy", type: :request do
  it "shows the policy to guests in the marketing layout" do
    get privacy_path

    expect(response).to have_http_status(:ok)
    assert_select "meta[name=daybook-layout][content=marketing]"
    assert_select "h1", "How Daybook handles your data"
    assert_select "link[rel=canonical][href=?]", "http://www.example.com/privacy"
    assert_select "a[href=?]", "mailto:support@accruett.com"
    assert_select "a[href=?]", new_session_path, text: "Sign in"
  end

  it "names the data fiduciary, where data is stored and how deletion works" do
    get privacy_path

    expect(response.body).to include("Accruett, an individual based in India",
      "Digital Personal Data Protection Act, 2023", "Mumbai (ap-south-1)", "within 30 days",
      "aged 18 and over")
  end

  it "says how long sign-in records last and which cookies are set" do
    get privacy_path

    expect(response.body).to include("after 30 days without use", "Daybook sets two cookies")
  end

  it "says sign-ups are checked by Cloudflare and their IP address kept for a day" do
    get privacy_path

    expect(response.body).to include("Cloudflare Turnstile",
      "Cloudflare for checking sign-ups for bots", "for one day")
  end

  it "covers no-email accounts" do
    get privacy_path

    expect(response.body).to include("A no-email account:", "recovery codes",
      "after 6 months without use", "notice in Daybook instead",
      "use Settings to download or delete")
  end

  it "offers signed-in users a way back to the app" do
    sign_in(create(:user))

    get privacy_path

    expect(response).to have_http_status(:ok)
    assert_select "a[href=?]", root_path, text: "Open Daybook"
    assert_select "a[href=?]", new_session_path, false
  end

  it "is linked from the marketing page, sign-in, sign-up and the account menu" do
    get root_path
    assert_select "footer a[href=?]", privacy_path
    assert_select "main a[href=?]", privacy_path, text: "Read the privacy policy"

    get new_session_path
    assert_select "footer a[href=?]", privacy_path

    get new_email_registration_path
    assert_select "form p.form-text a[href=?]", privacy_path, text: "Privacy policy"

    sign_in(create(:user))
    get root_path
    assert_select ".dropdown-menu a[href=?]", privacy_path
  end
end
