require "rails_helper"

RSpec.describe "Confirmations", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, :unconfirmed) }
  let(:token) { user.generate_token_for(:email_confirmation) }

  describe "GET /confirmations/:token" do
    it "confirms the email and lets the user sign in" do
      get confirmation_path(token)

      expect(response).to redirect_to(new_session_path)
      expect(user.reload.email_confirmed?).to be(true)

      sign_in(user)
      expect(response).to redirect_to(root_url)
    end

    it "rejects an invalid token" do
      get confirmation_path("bogus")

      expect(response).to redirect_to(new_confirmation_path)
      expect(user.reload.email_confirmed?).to be(false)
    end

    it "rejects an expired token" do
      token

      travel 3.days do
        get confirmation_path(token)
      end

      expect(response).to redirect_to(new_confirmation_path)
      expect(user.reload.email_confirmed?).to be(false)
    end

    it "rejects a token that has already been used" do
      get confirmation_path(token)
      confirmed_at = user.reload.email_confirmed_at

      get confirmation_path(token)

      expect(response).to redirect_to(new_confirmation_path)
      expect(user.reload.email_confirmed_at).to eq(confirmed_at)
    end
  end

  describe "GET /confirmations/new" do
    it "renders the resend form prefilled with the email" do
      get new_confirmation_path(email_address: "asha@example.com")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("asha@example.com")
    end
  end

  describe "POST /confirmations" do
    it "re-sends the confirmation email to an unconfirmed user" do
      expect { post confirmations_path, params: { email_address: user.email_address } }
        .to have_enqueued_mail(UsersMailer, :email_confirmation)

      expect(response).to redirect_to(new_session_path)
    end

    it "sends nothing to a confirmed user but responds the same way" do
      confirmed = create(:user)

      expect { post confirmations_path, params: { email_address: confirmed.email_address } }
        .not_to have_enqueued_mail

      expect(response).to redirect_to(new_session_path)
    end

    it "sends nothing for an unknown email but responds the same way" do
      expect { post confirmations_path, params: { email_address: "nobody@example.com" } }
        .not_to have_enqueued_mail

      expect(response).to redirect_to(new_session_path)
    end

    describe "rate limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      before do
        allow(ConfirmationsController.cache_store).to receive(:increment) do |*args, **options|
          store.increment(*args, **options)
        end
      end

      it "sends at most 3 an hour to one address, however it's typed and wherever from" do
        3.times do |n|
          post confirmations_path, params: { email_address: user.email_address },
            headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
        end

        expect {
          post confirmations_path, params: { email_address: user.email_address.upcase },
            headers: { "REMOTE_ADDR" => "203.0.113.99" }
        }.not_to have_enqueued_mail

        expect(response).to redirect_to(new_session_path)
        expect(flash[:notice])
          .to eq("Confirmation instructions sent (if an unconfirmed account uses that email).")
      end

      it "still sends to other addresses" do
        3.times do |n|
          post confirmations_path, params: { email_address: "someone-else@example.com" },
            headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
        end

        expect { post confirmations_path, params: { email_address: user.email_address } }
          .to have_enqueued_mail(UsersMailer, :email_confirmation)
      end
    end
  end
end
