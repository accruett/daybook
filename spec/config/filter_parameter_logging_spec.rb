require "rails_helper"

RSpec.describe "log filtering" do
  let(:filter) { ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters) }

  it "filters entry data and notes from the web form" do
    params = { "entry" => { "logged_on" => "2026-10-18", "note" => "Felt tired",
                            "data" => { "duration" => { "hours" => "1" } } } }

    expect(filter.filter(params)["entry"]).to eq(
      "logged_on" => "2026-10-18", "note" => "[FILTERED]", "data" => "[FILTERED]"
    )
  end

  it "filters entry data and notes from MCP tool calls" do
    params = { "method" => "tools/call",
               "params" => { "arguments" => { "logged_on" => "2026-10-18",
                                              "data" => { "bed_time" => "23:00" },
                                              "note" => "Late night" } } }

    expect(filter.filter(params).dig("params", "arguments")).to eq(
      "logged_on" => "2026-10-18", "data" => "[FILTERED]", "note" => "[FILTERED]"
    )
  end

  it "filters secrets and personal details" do
    params = { "password" => "x", "code" => "x", "code_verifier" => "x", "refresh_token" => "x",
               "email_address" => "x", "login" => "x", "username" => "x", "text" => "x",
               "recovery_code" => "x", "recovery_codes_password" => "x",
               "user" => { "name" => "x" } }

    expect(filter.filter(params)).to eq(
      "password" => "[FILTERED]", "code" => "[FILTERED]", "code_verifier" => "[FILTERED]",
      "refresh_token" => "[FILTERED]", "email_address" => "[FILTERED]", "login" => "[FILTERED]",
      "username" => "[FILTERED]", "text" => "[FILTERED]", "recovery_code" => "[FILTERED]",
      "recovery_codes_password" => "[FILTERED]", "user" => { "name" => "[FILTERED]" }
    )
  end

  it "keeps job arguments out of the logs" do
    expect(ActionMailer::MailDeliveryJob.log_arguments?).to be(false)
  end
end
