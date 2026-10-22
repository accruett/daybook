require "rails_helper"

RSpec.describe "Settings account", type: :request do
  let(:user) { create(:user, name: "Asha Rao", email_address: "asha@example.com") }

  describe "GET /settings/account" do
    it "sends guests to sign in" do
      get settings_account_path

      expect(response).to redirect_to(new_session_path)
    end

    it "shows the name and email" do
      sign_in(user)

      get settings_account_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Asha Rao", "asha@example.com")
    end

    it "shows a no-email user's username, with no name form" do
      sign_in(create(:user, :no_email, username: "calm-otter-4821"))

      get settings_account_path

      expect(response.body).to include("Your username, password, devices and data.")
      assert_select ".form-label", text: "Username"
      assert_select ".fw-semibold", text: "calm-otter-4821"
      assert_select "input[name='user[name]']", count: 0
    end

    it "shows as the Account tab of Settings" do
      sign_in(user)

      get settings_account_path

      assert_select "h1", text: "Settings"
      assert_select ".db-nav-underline a.active[aria-current=page][href=?]", settings_account_path,
        text: "Account"
      assert_select ".db-nav-underline a:not(.active)[href=?]", settings_connected_apps_path,
        text: "Connected apps"
    end

    it "links to the data download" do
      sign_in(user)

      get settings_account_path

      assert_select "a[href=?][data-turbo=false]", settings_account_export_path(format: :json),
        text: "Download"
    end

    it "is linked once from the account menu as Settings" do
      sign_in(user)

      get root_path

      assert_select ".dropdown-menu a[href=?]", settings_account_path, text: "Settings"
      assert_select ".dropdown-menu a[href=?]", settings_connected_apps_path, false
    end

    it "lists signed-in devices and marks this one" do
      other_session = user.sessions.create!(ip_address: "203.0.113.9",
        user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:131.0) " \
          "Gecko/20100101 Firefox/131.0")
      sign_in(user)

      get settings_account_path

      assert_select ".badge", text: "This device", count: 1
      expect(response.body).to include("Firefox on Windows", "203.0.113.9")
      assert_select "form[action=?]", settings_account_session_path(other_session)
      assert_select "form[action=?]", settings_account_session_path(user.sessions.last), false
      assert_select "form[action=?]", settings_account_other_sessions_path
    end

    it "hides Sign out all other devices when there are none" do
      sign_in(user)

      get settings_account_path

      assert_select "form[action=?]", settings_account_other_sessions_path, false
    end
  end

  describe "PATCH /settings/account" do
    before { sign_in(user) }

    it "saves the name" do
      patch settings_account_path, params: { user: { name: "Asha R." } }

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:notice]).to eq("Your name is saved.")
      expect(user.reload.name).to eq("Asha R.")
    end

    it "re-renders with an error when the name is blank" do
      patch settings_account_path, params: { user: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("is-invalid", "Name can&#39;t be blank")
      assert_select ".db-nav-underline a.active[aria-current=page][href=?]", settings_account_path
      expect(user.reload.name).to eq("Asha Rao")
    end

    it "re-renders with an error when the name is too long" do
      patch settings_account_path, params: { user: { name: "a" * 101 } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name is too long")
    end

    it "ignores an email address in the params" do
      patch settings_account_path,
        params: { user: { name: "Asha", email_address: "new@example.com" } }

      expect(user.reload.email_address).to eq("asha@example.com")
    end
  end

  describe "DELETE /settings/account" do
    before { sign_in(user) }

    def delete_account(password: "password")
      delete settings_account_path, params: { current_password: password }
    end

    it "opens a closed modal with the Delete account form, which leaves Turbo out" do
      get settings_account_path

      assert_select "button[data-bs-toggle=modal][data-bs-target=?]", "#delete-account-modal",
        text: "Delete account"
      assert_select "#delete-account-modal[data-modal-open-value]", false
      assert_select "#delete-account-modal[data-controller=modal]" do
        assert_select "form[action=?][data-turbo=false]", settings_account_path do
          assert_select "input[name=_method][value=delete]"
          assert_select "input[type=password][name=current_password]"
          assert_select "input[type=submit][value=Delete]"
        end
      end
    end

    it "asks for confirmation before submitting" do
      get settings_account_path

      assert_select "form[action=?][data-controller=confirm]" \
        "[data-action=?][data-confirm-message-value=?]", settings_account_path,
        "submit->confirm#ask",
        "Delete your Daybook account? This can't be undone."
    end

    it "deletes the account, signs out and shows a notice on the marketing page" do
      delete_account

      expect(response).to redirect_to(root_path)
      expect(User.exists?(user.id)).to be(false)

      follow_redirect!

      assert_select "meta[name=daybook-layout][content=marketing]"
      assert_select ".alert.alert-primary[role=status]", "Your Daybook account is deleted."
      get settings_account_path
      expect(response).to redirect_to(new_session_path)
    end

    it "keeps the account and reopens the modal with the error when the password is wrong" do
      delete_account(password: "wrong")

      expect(response).to have_http_status(:unprocessable_content)
      expect(User.exists?(user.id)).to be(true)
      assert_select "#delete-account-modal[data-modal-open-value]" do
        assert_select "#current_password.is-invalid"
        assert_select ".invalid-feedback", "Current password is incorrect"
      end
      assert_select "#user_password_challenge.is-invalid", false
      assert_select ".db-nav-underline a.active[aria-current=page][href=?]", settings_account_path
    end

    it "shows how many attempts are left" do
      allow(Settings::AccountsController.cache_store).to receive(:increment).and_return(1)

      delete_account(password: "wrong")

      assert_select ".form-text", "2 attempts left this hour."
    end

    it "counts attempts per user for an hour" do
      allow(Settings::AccountsController.cache_store).to receive(:increment).and_return(1)

      delete_account(password: "wrong")

      expect(Settings::AccountsController.cache_store).to have_received(:increment)
        .with("account-delete:#{user.id}", 1, expires_in: 1.hour)
    end

    it "stops after 3 attempts in an hour, even with the right password" do
      allow(Settings::AccountsController.cache_store).to receive(:increment).and_return(4)

      delete_account

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:alert]).to eq("Too many attempts to delete your account. Try again in an hour.")
      expect(User.exists?(user.id)).to be(true)
    end
  end
end
