require "rails_helper"

RSpec.describe "Passwords", type: :request do
  let(:user) { create(:user) }
  let(:token) { user.password_reset_token }

  describe "GET /passwords/new" do
    it "renders the forgot password form" do
      get new_password_path

      expect(response).to have_http_status(:ok)
    end

    it "links to recovery codes for accounts without an email" do
      get new_password_path

      expect(response.body).to include(new_recovery_path)
    end
  end

  describe "PUT /passwords/:token" do
    it "updates the password and redirects to sign in" do
      put password_path(token),
        params: { password: "new-password", password_confirmation: "new-password" }

      expect(response).to redirect_to(new_session_path)
      expect(user.reload.authenticate("new-password")).to be_truthy
    end

    it "re-renders the form with errors when the passwords do not match" do
      put password_path(token),
        params: { password: "new-password", password_confirmation: "different" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("doesn&#39;t match Password")
    end

    it "rejects a blank password and keeps the user's sessions" do
      user.sessions.create!

      put password_path(token), params: { password: "", password_confirmation: "" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.sessions.count).to eq(1)
      expect(user.reload.authenticate("password")).to be_truthy
    end

    it "rejects a password sent without a confirmation" do
      put password_path(token), params: { password: "new-password" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.authenticate("new-password")).to be(false)
    end
  end
end
