require "rails_helper"

RSpec.describe "Account other sessions", type: :request do
  let(:user) { create(:user) }
  let!(:other_session) { user.sessions.create! }

  it "sends guests to sign in" do
    delete settings_account_other_sessions_path

    expect(response).to redirect_to(new_session_path)
    expect(Session.exists?(other_session.id)).to be(true)
  end

  it "signs out every other device and keeps this one" do
    someone_else = create(:user).sessions.create!
    sign_in(user)

    delete settings_account_other_sessions_path

    expect(response).to redirect_to(settings_account_path)
    expect(flash[:notice]).to eq("Signed out of your other devices.")
    expect(user.sessions.count).to eq(1)
    expect(Session.exists?(someone_else.id)).to be(true)

    get settings_account_path

    expect(response).to have_http_status(:ok)
  end
end
