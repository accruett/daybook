require "rails_helper"

RSpec.describe "Account sessions", type: :request do
  let(:user) { create(:user) }
  let!(:other_session) do
    user.sessions.create!(user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:131.0) " \
      "Gecko/20100101 Firefox/131.0")
  end

  it "sends guests to sign in" do
    delete settings_account_session_path(other_session)

    expect(response).to redirect_to(new_session_path)
    expect(Session.exists?(other_session.id)).to be(true)
  end

  context "when signed in" do
    before { sign_in(user) }

    it "signs out another of the user's devices" do
      delete settings_account_session_path(other_session)

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:notice]).to eq("Signed out of Firefox on Windows.")
      expect(Session.exists?(other_session.id)).to be(false)
    end

    it "can't sign out another user's device" do
      someone_else = create(:user).sessions.create!

      delete settings_account_session_path(someone_else)

      expect(response).to have_http_status(:not_found)
      expect(Session.exists?(someone_else.id)).to be(true)
    end

    it "can't sign out the current device" do
      current = user.sessions.order(:created_at).last

      delete settings_account_session_path(current)

      expect(response).to have_http_status(:not_found)
      expect(Session.exists?(current.id)).to be(true)
    end
  end
end
