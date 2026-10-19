require "rails_helper"

RSpec.describe "Registrations", type: :request do
  describe "GET /register" do
    it "asks how to sign in, linking to the email and no-email forms" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      assert_select "h1", "Create your account"
      assert_select ".auth-form-card a.signup-choice", count: 2
      assert_select "a.signup-choice[href=?] .signup-choice-steps", new_email_registration_path,
        text: "(in 1 step)"
      assert_select "a.signup-choice[href=?] .signup-choice-steps", new_no_email_registration_path,
        text: "(in 2 steps)"
      assert_select "a.signup-choice[href=?]", new_no_email_registration_path,
        text: /Deleted after 6 months without use/
    end

    it "shows the same panel as sign in" do
      get new_registration_path

      assert_select ".auth-panel .auth-panel-title", text: /Every day,\s*accounted for\./
    end

    it "sends signed-in users to the dashboard" do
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

    it "sends signed-in users to the dashboard" do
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

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("doesn&#39;t match Password")
      assert_select "form[action=?]", "/register/email"
    end

    it "does not create a second account for a signed-in user" do
      sign_in(create(:user))

      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to redirect_to(root_path)
    end

    context "when rate limited" do
      it "re-renders the form keeping the name and email" do
        allow(RegistrationsController.cache_store).to receive(:increment).and_return(11)

        post registration_path, params: params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("Try again later.")
        expect(response.body).to include("asha@example.com")
      end
    end
  end
end
