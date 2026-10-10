require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user) }

  describe "GET /session/new" do
    it "renders the sign-in form" do
      get new_session_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Welcome back")
    end

    it "sends signed-in users to the dashboard" do
      sign_in(user)

      get new_session_path

      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /session" do
    it "signs in and redirects to the dashboard" do
      sign_in(user)

      expect(response).to redirect_to(root_url)
      expect(cookies[:session_id]).to be_present
    end

    it "re-renders the form when the password is wrong" do
      sign_in(user, password: "wrong-password")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Try another email address or password.")
    end

    it "shows the error as a toast that stays until dismissed" do
      sign_in(user, password: "wrong-password")

      assert_select "#toasts .toast.text-bg-danger[role=alert][data-bs-autohide=false]",
        text: /Try another email address or password\./
    end

    it "refuses an unconfirmed user and offers to resend the confirmation" do
      unconfirmed = create(:user, :unconfirmed)

      sign_in(unconfirmed)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(cookies[:session_id]).to be_blank
      expect(response.body).to include("Please confirm your email address before signing in.")
      expect(response.body)
        .to include(new_confirmation_path(email_address: unconfirmed.email_address))
    end

    it "does not reveal confirmation status when the password is wrong" do
      sign_in(create(:user, :unconfirmed), password: "wrong-password")

      expect(response.body).to include("Try another email address or password.")
      expect(response.body).not_to include("confirm your email")
    end
  end

  describe "DELETE /session" do
    it "signs out and redirects to sign in" do
      sign_in(user)

      delete session_path

      expect(response).to redirect_to(new_session_path)
      expect(user.sessions.count).to eq(0)
    end
  end
end
