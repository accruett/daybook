require "rails_helper"

RSpec.describe "Recoveries", type: :request do
  let(:user) { create(:user, :no_email) }

  before do
    create(:recovery_code, user:, code_digest: RecoveryCode.digest("abcd-2345"))
    create(:recovery_code, user:)
  end

  def recover(username: user.username, code: "abcd-2345", headers: {})
    post recovery_path, params: { username:, code:, password: "new-password",
      password_confirmation: "new-password" }, headers:
  end

  describe "GET /recover" do
    it "renders the form with the sign-out warning" do
      get new_recovery_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("This signs you out everywhere")
    end
  end

  describe "POST /recover" do
    it "resets the password and says how many codes are left" do
      recover

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq("Password reset. You have 1 recovery code left.")
      expect(user.reload.authenticate("new-password")).to be_truthy
    end

    it "finds the username typed with spaces instead of hyphens" do
      recover(username: user.username.tr("-", " "))

      expect(user.reload.authenticate("new-password")).to be_truthy
    end

    it "re-renders the form with the error for a wrong code" do
      recover(code: "zzzz-zzzz")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("That username and code don&#39;t match")
      expect(response.body).to include(user.username)
    end

    it "re-renders the form when the passwords don't match" do
      post recovery_path, params: { username: user.username, code: "abcd-2345",
        password: "new-password", password_confirmation: "different" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("doesn&#39;t match Password")
    end

    describe "rate limit" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      before do
        allow(RecoveriesController.cache_store).to receive(:increment) do |*args, **options|
          store.increment(*args, **options)
        end
      end

      it "refuses the 6th attempt at one username, however it's typed or wherever from" do
        5.times do |n|
          recover(code: "zzzz-zzzz", headers: { "REMOTE_ADDR" => "203.0.113.#{n}" })
        end

        recover(username: user.username.upcase.tr("-", " "),
          headers: { "REMOTE_ADDR" => "203.0.113.99" })

        expect(response).to redirect_to(new_recovery_path)
        expect(flash[:alert]).to eq("Try again later.")
        expect(user.reload.authenticate("password")).to be_truthy
      end

      it "refuses the 11th attempt from one address" do
        10.times { |n| recover(username: "calm-otter-#{9000 + n}") }

        recover

        expect(response).to redirect_to(new_recovery_path)
        expect(user.reload.authenticate("password")).to be_truthy
      end
    end
  end
end
