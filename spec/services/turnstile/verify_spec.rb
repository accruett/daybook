require "rails_helper"

RSpec.describe Turnstile::Verify, type: :service do
  let(:http) { instance_double(Net::HTTP) }

  def cloudflare_answers(response)
    allow(Net::HTTP).to receive(:start).and_yield(http)
    allow(http).to receive(:post).and_return(response)
  end

  def json(body)
    Net::HTTPOK.new("1.1", "200", "OK").tap do |response|
      allow(response).to receive(:body).and_return(body.to_json)
    end
  end

  it "passes a token Cloudflare accepts, sending the secret and address" do
    cloudflare_answers(json(success: true))

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(true)
    expect(http).to have_received(:post).with("/turnstile/v0/siteverify",
      "secret=1x0000000000000000000000000000000AA&response=token&remoteip=203.0.113.7")
  end

  it "refuses a token Cloudflare rejects" do
    cloudflare_answers(json(success: false, "error-codes" => [ "invalid-input-response" ]))

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(false)
  end

  it "refuses a missing token without asking Cloudflare" do
    allow(Net::HTTP).to receive(:start)

    expect(described_class.call(token: nil, ip: "203.0.113.7")).to be(false)
    expect(Net::HTTP).not_to have_received(:start)
  end

  it "lets the sign-up through when Cloudflare can't be reached" do
    allow(Net::HTTP).to receive(:start).and_raise(Net::OpenTimeout)

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(true)
  end

  it "lets the sign-up through when Cloudflare closes the connection early" do
    allow(Net::HTTP).to receive(:start).and_raise(EOFError)

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(true)
  end

  it "lets the sign-up through when Cloudflare's answer isn't JSON" do
    cloudflare_answers(Net::HTTPOK.new("1.1", "200", "OK").tap do |response|
      allow(response).to receive(:body).and_return("<html>Bad gateway</html>")
    end)

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(true)
  end

  it "lets the sign-up through when Cloudflare answers with an error" do
    cloudflare_answers(Net::HTTPServiceUnavailable.new("1.1", "503", "Unavailable"))

    expect(described_class.call(token: "token", ip: "203.0.113.7")).to be(true)
  end
end
