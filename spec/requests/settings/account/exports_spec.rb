require "rails_helper"

RSpec.describe "Account exports", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, name: "Asha Rao") }

  it "sends guests to sign in" do
    get settings_account_export_path(format: :json)

    expect(response).to redirect_to(new_session_path)
  end

  context "when signed in" do
    before { sign_in(user) }

    it "downloads the user's data as a JSON file" do
      travel_to Time.zone.local(2026, 10, 19, 10) do
        get settings_account_export_path(format: :json)
      end

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.headers["Content-Disposition"])
        .to include('attachment; filename="daybook-export-2026-10-19.json"')
      expect(response.parsed_body.dig("account", "name")).to eq("Asha Rao")
    end

    it "refuses more than 5 downloads an hour" do
      allow(Settings::Account::ExportsController.cache_store).to receive(:increment).and_return(6)

      get settings_account_export_path(format: :json)

      expect(response).to redirect_to(settings_account_path)
      expect(flash[:alert]).to eq("You can download your data 5 times an hour. Try again later.")
    end
  end
end
