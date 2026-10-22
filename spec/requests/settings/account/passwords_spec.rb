require "rails_helper"

RSpec.describe "Account passwords", type: :request do
  let(:user) { create(:user) }

  def change_password(**overrides)
    patch settings_account_password_path, params: { user: { password_challenge: "password",
      password: "new-password", password_confirmation: "new-password", **overrides } }
  end

  it "sends guests to sign in" do
    change_password

    expect(response).to redirect_to(new_session_path)
  end

  context "when signed in" do
    let!(:other_session) { user.sessions.create! }

    before { sign_in(user) }

    it "changes the password and signs out other devices only" do
      change_password

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:notice])
        .to eq("Password changed. Other devices and connected apps are signed out.")
      expect(user.reload.authenticate("new-password")).to be_truthy
      expect(Session.exists?(other_session.id)).to be(false)

      get settings_account_path

      expect(response).to have_http_status(:ok)
    end

    it "rejects a wrong current password" do
      change_password(password_challenge: "wrong")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("is-invalid", "Current password is invalid")
      expect(user.reload.authenticate("password")).to be_truthy
      expect(Session.exists?(other_session.id)).to be(true)
      assert_select ".db-nav-underline a.active[aria-current=page][href=?]", settings_account_path
    end

    it "stops after too many attempts" do
      allow(Settings::Account::PasswordsController.cache_store)
        .to receive(:increment).and_return(11)

      change_password

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:alert]).to eq("Try again later.")
      expect(user.reload.authenticate("password")).to be_truthy
    end

    it "rejects a confirmation that doesn't match" do
      change_password(password_confirmation: "different")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("doesn&#39;t match Password")
    end

    it "rejects a short new password" do
      change_password(password: "short", password_confirmation: "short")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Password is too short")
    end
  end
end
