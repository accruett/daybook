require "rails_helper"

RSpec.describe "config/deploy.yml" do
  deploy = YAML.load_file(Rails.root.join("config/deploy.yml"))
  proxy_timeout = deploy.dig("proxy", "response_timeout")
  thruster_timeout = deploy.dig("env", "clear", "HTTP_WRITE_TIMEOUT")

  it "gives kamal-proxy and Thruster the same response timeout" do
    expect(proxy_timeout).to eq(thruster_timeout)
  end

  it "waits longer than one AI provider call" do
    expect(proxy_timeout).to be > RubyLLM.config.request_timeout
  end
end
