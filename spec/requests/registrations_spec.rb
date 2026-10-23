require "rails_helper"

RSpec.describe "Registrations", type: :request do
  before { allow(Turnstile::Verify).to receive(:call).and_return(true) }

  describe "GET /register" do
    it "asks how to sign in, linking to the email and no-email forms" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      assert_select "h1", "Create your account"
      assert_select ".auth-form-card a.db-card-link", count: 2
      assert_select "a.db-card-link[href=?]", new_email_registration_path, text: /\(in 1 step\)/
      assert_select "a.db-card-link[href=?]", new_no_email_registration_path,
        text: /\(in 2 steps\)/
      assert_select "a.db-card-link[href=?]", new_no_email_registration_path,
        text: /Deleted after 6 months without use/
    end

    it "shows the same panel as sign in" do
      get new_registration_path

      assert_select ".auth-panel .auth-panel-title", text: /Every day,\s*accounted for\./
    end

    it "sends signed-in users home" do
      sign_in(create(:user))

      get new_registration_path

      expect(response).to redirect_to(root_path)
    end
  end

  describe "GET /register/email" do
    it "renders the sign-up form with a way back to the choice" do
      get new_email_registration_path

      expect(response).to have_http_status(:ok)
      assert_select ".auth-form-card form[action=?] input[name=?]", registration_path,
        "user[email_address]"
      assert_select ".auth-switch a[href=?]", new_registration_path, text: "Back"
    end

    it "shows the Turnstile check above the submit button" do
      get new_email_registration_path

      assert_select "form [data-controller=turnstile][data-turnstile-site-key-value=?]",
        "1x00000000000000000000AA"
      assert_select "[data-turnstile-target=error].d-none",
        text: /couldn't load\. If a blocker is on, allow challenges\.cloudflare\.com/
    end

    it "sends signed-in users home" do
      sign_in(create(:user))

      get new_email_registration_path

      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /register/email" do
    let(:params) do
      {
        user: {
          name: "Asha Rao",
          email_address: "asha@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    it "creates an unconfirmed user without signing them in" do
      expect { post registration_path, params: params }.to change(User, :count).by(1)

      expect(response).to redirect_to(new_session_path)
      expect(cookies[:session_id]).to be_blank
      expect(User.last.email_confirmed?).to be(false)

      follow_redirect!
      expect(response.body).to include("sent a confirmation link to asha@example.com")
    end

    it "emails a confirmation link" do
      expect { post registration_path, params: params }
        .to have_enqueued_mail(UsersMailer, :email_confirmation)
    end

    it "re-renders the form with errors when the input is invalid" do
      params[:user][:password_confirmation] = "different"

      expect { post registration_path, params: params }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("doesn&#39;t match Password")
      assert_select "form[action=?]", "/register/email"
    end

    it "does not create a second account for a signed-in user" do
      sign_in(create(:user))

      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to redirect_to(root_path)
    end

    it "refuses without passing Turnstile" do
      allow(Turnstile::Verify).to receive(:call).and_return(false)

      expect { post registration_path, params: params }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Please confirm you&#39;re not a robot.")
      expect(response.body).to include("asha@example.com")
    end

    it "refuses a disposable email address" do
      params[:user][:email_address] = "asha@mailinator.com"

      expect { post registration_path, params: params }.not_to change(User, :count)

      expect(response.body).to include("can&#39;t be a disposable address")
    end

    describe "sign-up limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      def sign_up(number)
        params[:user][:email_address] = "asha#{number}@example.com"
        post registration_path, params: params
      end

      before do
        allow(RegistrationsController.cache_store).to receive(:increment) do |*args, **opts|
          store.increment(*args, **opts)
        end
        allow(RegistrationsController.cache_store).to receive(:read_counter) do |*args|
          store.read_counter(*args)
        end
      end

      it "refuses a 4th account from one address in a day and tells support once" do
        3.times { |number| sign_up(number) }

        expect { sign_up(4) }.to change(User, :count).by(0)
          .and have_enqueued_mail(UsersMailer, :sign_up_limit_reached_for_support)
          .with("127.0.0.1", anything)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Too many accounts were created from this network")

        expect { sign_up(5) }
          .not_to have_enqueued_mail(UsersMailer, :sign_up_limit_reached_for_support)
      end

      it "doesn't count failed sign-ups" do
        params[:user][:password_confirmation] = "different"
        3.times { |number| sign_up(number) }
        params[:user][:password_confirmation] = "password123"

        expect { sign_up(4) }.to change(User, :count).by(1)
      end
    end

    context "when rate limited" do
      it "re-renders the form keeping the name and email" do
        allow(RegistrationsController.cache_store).to receive(:increment).and_return(11)

        post registration_path, params: params

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Try again later.")
        expect(response.body).to include("asha@example.com")
      end
    end
  end
end
