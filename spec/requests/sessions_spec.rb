require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user) }

  describe "GET /session/new" do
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

    it "describes Daybook by Accruett for link previews" do
      get new_session_path

      expect(response.body).to include(
        %(<meta content="Daybook by Accruett" property="og:site_name">),
        %(<meta content="http://www.example.com/icon.png" property="og:image">),
        %(<meta content="Every day, accounted for. A daily log for habits and finance." ) +
          %(property="og:description">),
        %(<meta content="Every day, accounted for. Daybook by Accruett is a daily log ) +
          %(for habits and finance." name="description">)
      )
    end

    it "shows the tagline under the logo for phones" do
      get new_session_path

      expect(response.body).to include(
        %(<p class="brand-tagline d-lg-none">Every day, accounted for.</p>)
      )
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
