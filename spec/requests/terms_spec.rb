require "rails_helper"

RSpec.describe "Terms of use", type: :request do
  it "shows the terms to guests in the marketing layout" do
    get terms_path

    expect(response).to have_http_status(:ok)
    assert_select "meta[name=daybook-layout][content=marketing]"
    assert_select "h1", "The rules for using Daybook"
    assert_select "link[rel=canonical][href=?]", "http://www.example.com/terms"
    assert_select "main a[href=?]", privacy_path, text: "Privacy policy"
  end

  it "limits liability, rules out financial advice and names Indian law" do
    get terms_path

    assert_select "h2", "Limitation of liability"
    assert_select "h2", "Not financial advice"
    expect(response.body).to include("To the fullest extent the law allows",
      "governed by the laws of India")
  end

  it "covers no-email accounts" do
    get terms_path

    expect(response.body).to include("get you back in",
      "deleted after 6 months without use", "available 7 days after you sign",
      "with a notice in Daybook")
  end

  it "shows signed-in users the terms too" do
    sign_in(create(:user))

    get terms_path

    expect(response).to have_http_status(:ok)
    assert_select "a[href=?]", root_path, text: "Open Daybook"
  end

  it "is linked from the marketing page, sign-in, sign-up, consent line and the account menu" do
    get root_path
    assert_select "footer a[href=?]", terms_path

    get new_session_path
    assert_select "footer a[href=?]", terms_path

    get new_email_registration_path
    assert_select "form p.form-text a[href=?]", terms_path, text: "Terms"

    sign_in(create(:user))
    get root_path
    assert_select ".dropdown-menu a[href=?]", terms_path
  end
end
