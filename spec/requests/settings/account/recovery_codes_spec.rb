require "rails_helper"

RSpec.describe "Account recovery codes", type: :request do
  let(:user) { create(:user, :no_email, username: "calm-otter-4821") }

  def make_codes(password: "password")
    post settings_account_recovery_codes_path, params: { recovery_codes_password: password }
  end

  it "sends guests to sign in" do
    make_codes

    expect(response).to redirect_to(new_session_path)
  end

  describe "the card on the account page" do
    it "shows how many codes are left" do
      create_list(:recovery_code, 7, user:)
      create(:recovery_code, :used, user:)
      sign_in(user)

      get settings_account_path

      assert_select "h2", text: "Recovery codes"
      expect(response.body).to include("7 of 10 left.")
      assert_select ".alert-warning", false
      assert_select "#recovery-codes-modal form[action=?][data-turbo=false]",
        settings_account_recovery_codes_path
    end

    it "warns when 2 or fewer are left" do
      create_list(:recovery_code, 2, user:)
      sign_in(user)

      get settings_account_path

      assert_select ".alert-warning", text: /Make new ones so you don't get locked out/
    end

    it "isn't shown to users with an email" do
      sign_in(create(:user))

      get settings_account_path

      assert_select "h2", text: "Recovery codes", count: 0
      assert_select "#recovery-codes-modal", false
    end
  end

  context "when signed in" do
    before { sign_in(user) }

    it "shows the new codes once, with the username and a download" do
      old_code = create(:recovery_code, user:)

      make_codes

      expect(response).to have_http_status(:ok)
      expect(RecoveryCode.exists?(old_code.id)).to be(false)
      assert_select "code", count: 10
      assert_select ".fw-semibold", text: "calm-otter-4821"
      assert_select "a[download='daybook-recovery-codes.txt'][href^='data:text/plain']"
      assert_select "[data-controller=clipboard] button", text: "Copy"
      assert_select "meta[name='turbo-cache-control'][content='no-cache']"
    end

    it "puts the username and codes in the download" do
      make_codes

      href = css_select("a[download]").first["href"]
      text = CGI.unescape(href.delete_prefix("data:text/plain;charset=utf-8,"))
      codes = css_select("code").map(&:text)

      expect(text).to include("Username: calm-otter-4821", *codes)
    end

    it "rejects a wrong password and keeps the old codes" do
      old_code = create(:recovery_code, user:)

      make_codes(password: "wrong")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Current password is incorrect")
      assert_select "#recovery-codes-modal[data-modal-open-value]"
      assert_select "#delete-account-modal[data-modal-open-value]", false
      expect(user.recovery_codes).to contain_exactly(old_code)
    end
  end

  it "is not found for users with an email" do
    sign_in(create(:user))

    make_codes

    expect(response).to have_http_status(:not_found)
    expect(RecoveryCode.count).to eq(0)
  end
end
