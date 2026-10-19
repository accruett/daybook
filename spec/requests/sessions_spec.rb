require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user) }

  describe "GET /login" do
    it "renders the sign-in form" do
      get new_session_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Welcome back")
    end

    it "asks for an email or username" do
      get new_session_path

      assert_select "label[for=login]", text: "Email or username"
      assert_select "input#login[type=text][autocomplete=username][autocapitalize=none]"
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

    it "signs in an account without an email by its username, in any case" do
      no_email = create(:user, :no_email, username: "calm-otter-4821")

      post session_path, params: { login: " Calm-Otter-4821 ", password: "password" }

      expect(response).to redirect_to(root_url)
      expect(no_email.sessions.count).to eq(1)
    end

    it "signs in by username typed with spaces or underscores instead of hyphens" do
      no_email = create(:user, :no_email, username: "calm-otter-4821")

      post session_path, params: { login: "calm otter_4821", password: "password" }

      expect(response).to redirect_to(root_url)
      expect(no_email.sessions.count).to eq(1)
    end

    it "re-renders the form when the password is wrong" do
      sign_in(user, password: "wrong-password")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Try another email, username or password.")
    end

    it "refuses a wrong password for a username" do
      sign_in(create(:user, :no_email), password: "wrong-password")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(cookies[:session_id]).to be_blank
    end

    it "shows the error as an inline alert" do
      sign_in(user, password: "wrong-password")

      assert_select ".auth-card .alert.alert-danger[role=alert]",
        text: /Try another email, username or password\./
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

      expect(response.body).to include("Try another email, username or password.")
      expect(response.body).not_to include("confirm your email")
    end

    describe "rate limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      before do
        allow(SessionsController.cache_store).to receive(:increment) do |*args, **options|
          store.increment(*args, **options)
        end
      end

      it "refuses the 11th attempt at one login, even from different addresses" do
        10.times do |n|
          post session_path, params: { login: user.email_address, password: "wrong" },
            headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
        end

        post session_path, params: { login: user.email_address.upcase, password: "password" },
          headers: { "REMOTE_ADDR" => "203.0.113.99" }

        expect(response).to redirect_to(new_session_path)
        expect(flash[:alert]).to eq("Try again later.")
        expect(cookies[:session_id]).to be_blank
      end

      it "counts a username however it's typed as one login" do
        create(:user, :no_email, username: "calm-otter-4821")
        10.times do |n|
          post session_path, params: { login: "calm otter #{'_' * n}4821", password: "wrong" }
        end

        post session_path, params: { login: "calm-otter-4821", password: "password" },
          headers: { "REMOTE_ADDR" => "203.0.113.99" }

        expect(response).to redirect_to(new_session_path)
        expect(flash[:alert]).to eq("Try again later.")
      end

      it "counts each login separately" do
        10.times do |n|
          post session_path, params: { login: "someone-else@example.com", password: "wrong" },
            headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
        end

        post session_path, params: { login: user.email_address, password: "password" },
          headers: { "REMOTE_ADDR" => "203.0.113.99" }

        expect(response).to redirect_to(root_url)
      end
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
