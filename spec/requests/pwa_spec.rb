require "rails_helper"

RSpec.describe "PWA manifest", type: :request do
  it "serves the branded manifest without signing in" do
    get pwa_manifest_path(format: :json)

    expect(response).to have_http_status(:ok)
    manifest = response.parsed_body
    expect(manifest).to include("name" => "Daybook by Accruett", "short_name" => "Daybook",
      "theme_color" => "#f5f1ea",
      "description" => "Every day, accounted for. A daily log for habits and finance.")
    expect(manifest["icons"].pluck("src", "purpose"))
      .to contain_exactly([ "/icon.png", "any" ], [ "/icon-maskable.png", "maskable" ])
  end

  it "is linked from the sign-in page" do
    get new_session_path

    expect(response.body).to include(%(rel="manifest"), "/apple-touch-icon.png")
  end
end
