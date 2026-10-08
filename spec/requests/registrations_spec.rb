require "rails_helper"

RSpec.describe "Registrations", type: :request do
  describe "GET /registration/new" do
    it "renders the sign-up form" do
      get new_registration_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Create your account")
    end

    it "sends signed-in users to the dashboard" do
      sign_in(create(:user))

      get new_registration_path

      expect(response).to redirect_to(root_path)
    end

    it "submits the form without Turbo so the welcome notice survives the layout switch" do
      get new_registration_path

      expect(response.body).to include('data-turbo="false"')
    end
  end

  describe "POST /registration" do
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

    it "creates the user, signs them in and redirects to the dashboard" do
      expect { post registration_path, params: params }.to change(User, :count).by(1)

      expect(response).to redirect_to(root_url)
      expect(cookies[:session_id]).to be_present

      follow_redirect!
      expect(response.body).to include("Good to see you, Asha.")
    end

    it "re-renders the form with errors when the input is invalid" do
      params[:user][:password_confirmation] = "different"

      expect { post registration_path, params: params }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("doesn&#39;t match Password")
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
