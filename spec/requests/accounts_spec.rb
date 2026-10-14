require "rails_helper"

RSpec.describe "Accounts", type: :request do
  let(:user) { create(:user, name: "Asha Rao", email_address: "asha@example.com") }

  describe "GET /account" do
    it "sends guests to sign in" do
      get account_path

      expect(response).to redirect_to(new_session_path)
    end

    it "shows the name and email" do
      sign_in(user)

      get account_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Asha Rao", "asha@example.com")
    end

    it "shows as the Account tab of Settings" do
      sign_in(user)

      get account_path

      assert_select "h1", text: "Settings"
      assert_select ".settings-tabs a.active[aria-current=page][href=?]", account_path,
        text: "Account"
      assert_select ".settings-tabs a:not(.active)[href=?]", oauth_authorized_applications_path,
        text: "Connected apps"
    end

    it "is linked once from the account menu as Settings" do
      sign_in(user)

      get root_path

      assert_select ".dropdown-menu a[href=?]", account_path, text: "Settings"
      assert_select ".dropdown-menu a[href=?]", oauth_authorized_applications_path, false
    end
  end

  describe "PATCH /account" do
    before { sign_in(user) }

    it "saves the name" do
      patch account_path, params: { user: { name: "Asha R." } }

      expect(response).to redirect_to(account_path)
      expect(flash[:notice]).to eq("Your name is saved.")
      expect(user.reload.name).to eq("Asha R.")
    end

    it "re-renders with an error when the name is blank" do
      patch account_path, params: { user: { name: "" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("is-invalid", "Name can&#39;t be blank")
      assert_select ".settings-tabs a.active[aria-current=page][href=?]", account_path
      expect(user.reload.name).to eq("Asha Rao")
    end

    it "re-renders with an error when the name is too long" do
      patch account_path, params: { user: { name: "a" * 101 } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Name is too long")
    end

    it "ignores an email address in the params" do
      patch account_path, params: { user: { name: "Asha", email_address: "new@example.com" } }

      expect(user.reload.email_address).to eq("asha@example.com")
    end
  end
end
