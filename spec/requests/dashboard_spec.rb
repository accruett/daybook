require "rails_helper"

RSpec.describe "Dashboard", type: :request do
  it "redirects guests to sign in" do
    get root_path

    expect(response).to redirect_to(new_session_path)
  end

  it "greets a signed-in user" do
    user = create(:user, name: "Asha Rao")
    sign_in(user)

    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Good to see you, Asha.")
  end
end
