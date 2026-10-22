require "rails_helper"

RSpec.describe "AI settings", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  before { sign_in(user) }

  describe "GET /settings/ai" do
    it "shows Tell Daybook off by default" do
      get settings_ai_path

      expect(response).to have_http_status(:ok)
      assert_select ".db-nav-underline a.active[aria-current=page]", text: "AI"
      assert_select "input#user_ai_provider_[checked]"
      assert_select "label[for=user_ai_provider_anthropic]", text: /\AClaude/
    end

    it "shows each AI with its logo" do
      get settings_ai_path

      assert_select "label[for=user_ai_provider_anthropic] i.bi-claude"
      assert_select "label[for=user_ai_provider_openai] i.bi-openai"
      assert_select "label[for=user_ai_provider_gemini] i.bi-google"
    end

    it "shows what each AI costs and the credits left" do
      user.update!(created_at: Time.zone.local(2026, 3, 15, 9))
      travel_to Time.zone.local(2026, 10, 21, 10) do
        create(:agent_request, user:, credits: 3, created_at: Time.zone.local(2026, 10, 21, 9))
        create(:agent_request, user:, credits: 10, created_at: Time.zone.local(2026, 10, 16))

        get settings_ai_path
      end

      assert_select "label[for=user_ai_provider_anthropic]", text: /3 credits a message/
      assert_select "label[for=user_ai_provider_gemini]", text: /1 credit a message/
      assert_select "dd", text: /87 of 100 left, back on\s+Sunday 15 Nov/
      assert_select "dd", text: /22 of 25 left, back tomorrow/
      assert_select "dt button[data-controller=popover][data-bs-trigger=focus]" \
        "[aria-label='About the daily limit']" do |button|
        expect(button.attr("data-bs-content").value)
          .to eq("Up to a quarter of the month's credits a day, so they last all month.")
      end
    end

    it "doesn't mention unlocking for an account with an email" do
      get settings_ai_path

      assert_select ".alert", count: 0
    end

    context "for a new no-email account" do
      let(:user) { create(:user, :no_email) }

      around { |example| travel_to(Time.zone.local(2026, 10, 19, 10)) { example.run } }

      it "says when Tell Daybook unlocks and still offers each AI" do
        get settings_ai_path

        assert_select ".alert", text: "Tell Daybook unlocks on Monday 26 Oct."
        assert_select "input#user_ai_provider_anthropic:not([disabled])"
      end
    end
  end

  describe "PATCH /settings/ai" do
    it "switches Tell Daybook to the chosen AI" do
      patch settings_ai_path, params: { user: { ai_provider: "gemini" } }

      expect(response).to redirect_to(settings_ai_path)
      expect(flash[:notice]).to eq("Tell Daybook now uses Gemini.")
      expect(user.reload.ai_provider).to eq("gemini")
    end

    it "switches Tell Daybook off" do
      user.update!(ai_provider: "openai")

      patch settings_ai_path, params: { user: { ai_provider: "" } }

      expect(flash[:notice]).to eq("Tell Daybook is off.")
      expect(user.reload.ai_provider).to be_nil
    end

    it "rejects an AI that isn't offered" do
      patch settings_ai_path, params: { user: { ai_provider: "mistral" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(user.reload.ai_provider).to be_nil
    end
  end

  it "gives examples from the switched-on trackers, even while Tell Daybook is off" do
    create(:tracker_subscription, user:, tracker: create(:tracker, suggestion: "Read for 20 min"))

    get settings_ai_path

    assert_select "li", text: "“Read for 20 min”"
  end

  describe "Tell Daybook button" do
    before { create(:tracker_subscription, user:) }

    it "shows on Habits only once an AI is chosen" do
      get root_path
      assert_select ".agent-fab", count: 0

      user.update!(ai_provider: "anthropic")
      get root_path
      assert_select "button.agent-fab[data-bs-target='#agent-panel'] i.bi-stars"
      assert_select ".agent-fab-label", text: "Tell Daybook"
    end

    it "opens a chat panel with suggestions from the switched-on trackers" do
      user.update!(ai_provider: "anthropic")
      user.tracker_subscriptions.sole.tracker.update!(suggestion: "Coded for 2 hours")

      get root_path

      assert_select "#agent-panel-dock[data-turbo-permanent] #agent-panel" \
        ".offcanvas[data-bs-backdrop=static]" do
        assert_select "#agent-status", text: /Claude ·\s+25 credits left today/
        assert_select ".agent-suggestions button", text: "Coded for 2 hours"
        assert_select "form[action='#{agent_path}'] textarea[name=text]"
      end
    end

    it "shows on Finance once an AI is chosen" do
      %w[ income expense investment ].each { |key| create(:tracker, :finance, key:) }
      Finance::Enable.call(user:)
      user.update!(ai_provider: "anthropic")

      get finance_path
      assert_select ".agent-fab"
    end

    context "for a no-email account" do
      let(:user) { create(:user, :no_email, ai_provider: "anthropic", created_at:) }

      context "made 6 days ago" do
        let(:created_at) { 6.days.ago }

        it "stays hidden" do
          get root_path
          assert_select ".agent-fab", count: 0
          assert_select "#agent-panel", count: 0
        end
      end

      context "made 7 days ago" do
        let(:created_at) { 7.days.ago }

        it "shows" do
          get root_path
          assert_select ".agent-fab"
        end
      end
    end
  end
end
