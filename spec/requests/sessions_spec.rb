require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user) }

  describe "GET /login" do
    it "renders the sign-in form" do
      get new_session_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Welcome back")
    end

    it "shows Daybook as an Accruett product" do
      get new_session_path

      expect(response.body).to include("by Accruett", "Daybook is an Accruett product",
        "https://accruett.com")
    end

    it "leaves search and link preview tags to the landing page" do
      get new_session_path

      assert_select "meta[property='og:description']", false
      assert_select "meta[name=description]", false
    end

    it "shows the panel with a sample week and what's left over" do
      get new_session_path

      assert_select ".auth-panel .auth-mini-week .auth-week-cell", 14
      assert_select ".auth-panel .auth-left-over", text: /Left over this month/
    end

    it "shows the tagline under the logo for phones" do
      get new_session_path

      expect(response.body).to include(
        %(<p class="brand-tagline d-lg-none">Every day, accounted for.</p>)
      )
    end

    it "follows the system theme when no theme is saved" do
      get new_session_path

      assert_select "html[data-theme-choice=system]:not([data-bs-theme])"
      assert_select "meta[name=theme-color][media=?]", "(prefers-color-scheme: dark)"
    end

    it "renders the theme saved in the cookie" do
      cookies[:theme] = "dark"

      get new_session_path

      assert_select "html[data-theme-choice=dark][data-bs-theme=dark]"
      assert_select "meta[name=theme-color][content='#0d1317'][media=all]"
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

    it "marks the user active" do
      sign_in(user)

      expect(user.reload.last_active_at).to be_within(1.second).of(Time.current)
    end

    it "re-renders the form when the password is wrong" do
      sign_in(user, password: "wrong-password")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Try another email address or password.")
    end

    it "shows the error as an inline alert" do
      sign_in(user, password: "wrong-password")

      assert_select ".auth-card .alert.alert-danger[role=alert]",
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

    it "signs out without Turbo so the notice survives the switch to the auth layout" do
      sign_in(user)

      get root_path

      assert_select "form[action=?][data-turbo=false]", session_path
    end

    it "shows a signed-out notice" do
      sign_in(user)

      delete session_path
      follow_redirect!

      assert_select ".auth-card .alert.alert-primary[role=status]", text: /You've signed out\./
    end
  end
end
