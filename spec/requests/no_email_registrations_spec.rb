require "rails_helper"

RSpec.describe "No-email registrations", type: :request do
  before { allow(Turnstile::Verify).to receive(:call).and_return(true) }

  def username_on_page
    css_select("#username").first["value"]
  end

  def register(password_confirmation: "password123", no_email_warning: "1", headers: {})
    post no_email_registration_path, params: { user: { username: "picked-by-me-1234",
      password: "password123", password_confirmation:, no_email_warning: } }, headers:
  end

  describe "GET /register/no_email" do
    it "shows a generated username, read-only, for password managers to save" do
      get new_no_email_registration_path

      expect(response).to have_http_status(:ok)
      assert_select "input#username[readonly][autocomplete=username]:not([name])"
      expect(username_on_page).to match(/\A[a-z]+-[a-z]+-\d{4}\z/)
      assert_select "a[aria-label='Give me another username']", text: /Another/
    end

    it "shows step 1 of 2" do
      get new_no_email_registration_path

      assert_select ".auth-form-card .db-steps li[aria-current=step]",
        text: /Step 1 of 2:\s*Account/
      assert_select ".db-steps li:not(.is-current):not(.is-done)", text: /Recovery codes/
    end

    it "sends signed-in users home" do
      sign_in(create(:user))

      get new_no_email_registration_path

      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /register/no_email" do
    it "creates the account with the username shown, signs in and goes to step 2" do
      get new_no_email_registration_path
      shown = username_on_page

      expect { register }.to change(User, :count).by(1)

      user = User.last
      expect(user).to have_attributes(username: shown, name: shown, email_address: nil)
      expect(user.sessions.count).to eq(1)
      expect(user.last_active_at).to be_present
      expect(response).to redirect_to(no_email_recovery_codes_path)
    end

    it "keeps the username when the form is re-rendered" do
      get new_no_email_registration_path
      shown = username_on_page

      register(password_confirmation: "different")

      expect(response).to have_http_status(:unprocessable_content)
      expect(username_on_page).to eq(shown)
    end

    it "re-renders the form when the warning isn't ticked" do
      get new_no_email_registration_path

      expect { register(no_email_warning: "0") }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("This box must be ticked")
    end

    it "sends a post without a generated username back to the form" do
      expect { register }.not_to change(User, :count)

      expect(response).to redirect_to(new_no_email_registration_path)
    end

    it "refuses without passing Turnstile" do
      allow(Turnstile::Verify).to receive(:call).and_return(false)
      get new_no_email_registration_path

      expect { register }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Please confirm you&#39;re not a robot.")
    end

    it "refuses once 3 accounts were created from the address today" do
      allow(NoEmailRegistrationsController.cache_store).to receive(:read_counter)
        .with("sign-ups:127.0.0.1").and_return(3)
      get new_no_email_registration_path

      expect { register }.not_to change(User, :count)

      expect(response.body).to include("Too many accounts were created from this network")
    end

    describe "rate limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      before do
        allow(NoEmailRegistrationsController.cache_store).to receive(:increment) do |*args, **opts|
          store.increment(*args, **opts)
        end
      end

      it "refuses the 6th signup attempt from one address in a day" do
        get new_no_email_registration_path
        5.times { register(password_confirmation: "different") }

        expect { register }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Try again tomorrow.")
      end
    end
  end

  describe "step 2" do
    def codes_on_page
      css_select(".recovery-sheet-code").map(&:text)
    end

    def sign_up
      get new_no_email_registration_path
      register
      User.last
    end

    it "shows the username and 10 working codes, and the same ones again on reload" do
      user = sign_up

      get no_email_recovery_codes_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(user.username)
      codes = codes_on_page
      expect(codes.size).to eq(10)
      expect(user.recovery_codes.pluck(:code_digest))
        .to match_array(codes.map { |code| RecoveryCode.digest(code) })

      get no_email_recovery_codes_path
      expect(codes_on_page).to eq(codes)
    end

    it "shows step 2 of 2 with the account step done" do
      sign_up

      get no_email_recovery_codes_path

      assert_select ".db-steps li.is-done", text: /Account/
      assert_select ".db-steps li.is-done i.bi-check-lg"
      assert_select ".auth-form-card .db-steps li[aria-current=step]",
        text: /Step 2 of 2:\s*Recovery codes/
    end

    it "makes new codes when the ones in the session no longer work" do
      user = sign_up
      get no_email_recovery_codes_path
      old_codes = codes_on_page

      Accounts::GenerateRecoveryCodes.call(user)
      get no_email_recovery_codes_path

      expect(codes_on_page).not_to include(*old_codes)
      expect(user.recovery_codes.exists?(code_digest: RecoveryCode.digest(codes_on_page.first)))
        .to be(true)
    end

    it "finishes signup with one of the codes, without using it up" do
      user = sign_up
      get no_email_recovery_codes_path
      code = codes_on_page.first

      patch no_email_recovery_codes_path, params: { code: }

      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("Your account is ready.")
      expect(user.reload.recovery_codes_saved_at).to be_present
      expect(user.recovery_codes.unused.count).to eq(10)
      expect(session[:recovery_codes]).to be_nil
    end

    it "re-renders the sheet with an error for a wrong code" do
      sign_up
      get no_email_recovery_codes_path
      codes = codes_on_page

      patch no_email_recovery_codes_path, params: { code: "zzzz-zzzz" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("isn&#39;t one of your codes")
      expect(codes_on_page).to eq(codes)
    end

    it "sends a finished account home" do
      sign_in(create(:user, :no_email))

      get no_email_recovery_codes_path

      expect(response).to redirect_to(root_path)
    end

    it "isn't there for an account with an email" do
      sign_in(create(:user))

      get no_email_recovery_codes_path

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "until the codes are saved" do
    before do
      sign_in(create(:user, :no_email, recovery_codes_saved_at: nil))
    end

    it "brings every signed-in page back to step 2" do
      [ root_path, settings_account_path, trackers_path, "/oauth/authorize" ].each do |path|
        get path

        expect(response).to redirect_to(no_email_recovery_codes_path)
      end
    end

    it "still lets the user sign out and read the policy and terms" do
      get privacy_path
      expect(response).to have_http_status(:ok)
      get terms_path
      expect(response).to have_http_status(:ok)

      delete session_path
      expect(response).to redirect_to(new_session_path)
    end
  end
end
