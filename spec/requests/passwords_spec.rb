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

    it "disconnects the user's AI apps" do
      application = Doorkeeper::Application.create!(name: "claude", confidential: false,
        redirect_uri: "https://claude.example.com/cb")
      access_token = OauthAccessToken.create!(application:, resource_owner_id: user.id,
        scopes: "mcp", expires_in: 1.hour, use_refresh_token: true)

      put password_path(token),
        params: { password: "new-password", password_confirmation: "new-password" }

      expect(access_token.reload).to be_revoked
    end
  end

  describe "POST /passwords" do
    let(:store) { ActiveSupport::Cache::MemoryStore.new }
    let(:notice) { "Password reset instructions sent (if user with that email address exists)." }

    before do
      allow(PasswordsController.cache_store).to receive(:increment) do |*args, **options|
        store.increment(*args, **options)
      end
    end

    it "sends the reset email" do
      expect { post passwords_path, params: { email_address: user.email_address } }
        .to have_enqueued_mail(PasswordsMailer, :reset)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq(notice)
    end

    it "sends at most 3 an hour to one address, however it's typed and wherever from" do
      3.times do |n|
        post passwords_path, params: { email_address: user.email_address },
          headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
      end

      expect {
        post passwords_path, params: { email_address: " #{user.email_address.upcase}" },
          headers: { "REMOTE_ADDR" => "203.0.113.99" }
      }.not_to have_enqueued_mail

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq(notice)
    end

    it "still sends to other addresses" do
      3.times do |n|
        post passwords_path, params: { email_address: "someone-else@example.com" },
          headers: { "REMOTE_ADDR" => "203.0.113.#{n}" }
      end

      expect { post passwords_path, params: { email_address: user.email_address } }
        .to have_enqueued_mail(PasswordsMailer, :reset)
    end
  end
end
