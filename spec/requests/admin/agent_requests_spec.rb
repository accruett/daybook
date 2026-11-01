require "rails_helper"

RSpec.describe "Admin agent requests", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:admin) { create(:user, is_admin: true) }
  let(:user) { create(:user, email_address: "asha@example.com") }

  around { |example| travel_to(Time.zone.local(2026, 10, 23, 15)) { example.run } }

  it "answers 404 to anyone who isn't the admin" do
    conversation = create(:agent_request, user:)
    sign_in(user)

    get admin_agent_requests_path
    expect(response).to have_http_status(:not_found)

    get admin_agent_request_path(conversation)
    expect(response).to have_http_status(:not_found)
  end

  it "lists today's conversations with their follow-ups added up" do
    conversation = create(:agent_request, user:, message: "Spent 450 on lunch",
      reply: "Which category?", input_tokens: 2000, output_tokens: 50, cost: 0.0002)
    create(:agent_request, user:, conversation:, message: "Eating out",
      reply: "Logged Expense.", input_tokens: 2500, output_tokens: 70, cost: 0.0003)
    create(:agent_request, user:, message: "yesterday", created_at: 1.day.ago)
    sign_in(admin)

    get admin_agent_requests_path

    expect(response).to have_http_status(:ok)
    assert_select "tbody tr", 1
    assert_select "tbody tr", text: /asha@example.com.*Claude.*Spent 450 on lunch.*Logged Expense/m
    assert_select "tbody tr td.text-end", text: /\A\s*(2|4,500|120|\$0\.00050)\s*\z/, count: 4
  end

  it "filters by a date range and provider" do
    create(:agent_request, user:, message: "monday claude", created_at: 3.days.ago)
    create(:agent_request, user:, provider: "gemini", message: "monday gemini",
      created_at: 3.days.ago)
    create(:agent_request, user:, message: "today claude")
    sign_in(admin)

    get admin_agent_requests_path(from: "2026-10-19", to: "2026-10-22", provider: "anthropic")

    assert_select "tbody tr", 1
    assert_select "tbody tr", text: /monday claude/
    assert_select "input[name=from][value='2026-10-19']"
    assert_select "input[name=provider][value=anthropic]"
  end

  it "shows a request from a deleted account" do
    create(:agent_request, user: nil, message: nil)
    sign_in(admin)

    get admin_agent_requests_path

    assert_select "tbody tr", text: /Deleted account.*Cleared/m
  end

  it "shows every turn of a conversation" do
    conversation = create(:agent_request, user:, message: "Spent 450 on lunch",
      reply: "Which category?", credits: 1)
    create(:agent_request, user:, conversation:, message: "Eating out", error: "RubyLLM::Error")
    sign_in(admin)

    get admin_agent_request_path(conversation)

    expect(response).to have_http_status(:ok)
    assert_select ".db-list li", 2
    assert_select ".db-list li:nth-child(1)",
      text: /Turn 1.*1 credit.*Spent 450 on lunch.*Which category\?/m
    assert_select ".db-list li:nth-child(2)", text: /Turn 2.*follow-up.*RubyLLM::Error.*Eating out/m
  end

  it "adds up a conversation's turns, with an unknown cost shown as a dash" do
    conversation = create(:agent_request, user:, input_tokens: 2000, output_tokens: 50,
      cost: 0.0002)
    create(:agent_request, user:, conversation:, input_tokens: 2500, output_tokens: 70,
      cost: nil)
    sign_in(admin)

    get admin_agent_request_path(conversation)

    assert_select ".db-stat-value", text: /\A\s*(2|4,500|120|—)\s*\z/, count: 4
  end

  it "answers 404 for a follow-up's id" do
    conversation = create(:agent_request, user:)
    follow_up = create(:agent_request, user:, conversation:)
    sign_in(admin)

    get admin_agent_request_path(follow_up)

    expect(response).to have_http_status(:not_found)
  end
end
