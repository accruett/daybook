require "rails_helper"

RSpec.describe "Agents", type: :request do
  let(:user) { create(:user, ai_provider: "anthropic") }
  let(:tracker) { create(:tracker, name: "Coding") }
  let(:chat) do
    DaybookAgent.chat(user:, agent_request: build(:agent_request, user:), provider: :anthropic,
      model: "claude-haiku-5-5", assume_model_exists: true)
  end
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }

  before do
    create(:tracker_subscription, user:, tracker:)
    allow(DaybookAgent).to receive(:chat).and_return(chat)
    sign_in(user)
  end

  def reply_with(content, log: true)
    allow(chat).to receive(:ask) do
      if log
        chat.tools[:log_entry].call(tracker_key: tracker.key, data: { "duration" => 90 })
      end
      chat.add_message(role: :assistant, content:)
    end
  end

  describe "POST /agent" do
    it "logs what the AI made of the text and refreshes the page" do
      reply_with("Logged 1h 30m of Coding; skipped the ₹300 expense.")

      expect { post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream }
        .to change(user.entries, :count).by(1)

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="append" target="agent-messages"',
        "Logged 1h 30m of Coding; skipped the ₹300 expense.", "Coding · 1h 30m",
        'action="refresh"')
      expect(response.body).not_to include("toast")
      assert_select "textarea[name=text]", text: ""
      assert_select "#agent-status", text: /Claude ·\s+9 credits left today/
      assert_select "#agent-status .text-danger", count: 0
      expect(chat).to have_received(:ask).with("coded 90 min")
    end

    it "names what was logged when the AI gives no reply" do
      reply_with("")

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response.body).to include("Updated Coding.", 'action="refresh"')
    end

    it "refreshes the page when the AI only changed an entry" do
      entry = create(:entry, tracker_subscription: user.tracker_subscriptions.sole,
        data: { duration: 30 })
      allow(chat).to receive(:ask) do
        chat.tools[:modify_entry].call(entry_id: entry.id, data: { "duration" => 45 })
        chat.add_message(role: :assistant, content: "")
      end

      post agent_path, params: { text: "make today's coding 45 minutes" }, headers: turbo_stream

      expect(response.body).to include("Updated Coding.", 'action="refresh"')
      expect(entry.reload.data).to eq("duration" => 45)
    end

    it "refreshes the page when the AI only deleted an entry" do
      entry = create(:entry, tracker_subscription: user.tracker_subscriptions.sole)
      allow(chat).to receive(:ask) do
        chat.tools[:delete_entry].call(entry_id: entry.id)
        chat.add_message(role: :assistant, content: "")
      end

      post agent_path, params: { text: "delete today's coding" }, headers: turbo_stream

      expect(response.body).to include("Updated Coding.", "agent-chip is-deleted",
        'action="refresh"')
      expect(Entry.exists?(entry.id)).to be(false)
    end

    it "sends at most 500 characters" do
      reply_with("Logged Coding.")

      post agent_path, params: { text: "a" * 600 }, headers: turbo_stream

      expect(chat).to have_received(:ask).with("a" * 500)
    end

    it "shows the AI's reply when nothing was logged" do
      reply_with("I couldn't match that to a tracker.", log: false)

      post agent_path, params: { text: "watered the plants" }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("I couldn&#39;t match that to a tracker.")
      expect(response.body).not_to include('action="refresh"')
      assert_select "textarea[name=text]", text: "watered the plants"
    end

    it "keeps the conversation in the form when the AI asks something" do
      allow(chat).to receive(:ask) do
        chat.tools[:ask_user].call(question: "What time did you wake up?")
        chat.add_message(role: :assistant, content: "What time did you wake up?")
      end

      post agent_path, params: { text: "slept at 10pm" }, headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("What time did you wake up?", 'action="refresh"')
      assert_select "textarea[name=text][placeholder=?]", "Your answer…", text: ""
      assert_select "input[name=conversation_id][value=?]", user.agent_requests.sole.id.to_s
    end

    it "continues the conversation it's sent and ends it once nothing is asked" do
      first = create(:agent_request, user:, message: "coded", reply: "For how long?",
        asked: true)
      reply_with("Logged Coding.")

      post agent_path, params: { text: "90 min", conversation_id: first.id },
        headers: turbo_stream

      expect(user.agent_requests.last.conversation).to eq(first)
      assert_select "input[name=conversation_id]:not([value])"
      assert_select "textarea[name=text][placeholder=?]", "What did you do?"
    end

    context "for a new no-email account" do
      let(:user) { create(:user, :no_email, ai_provider: "anthropic") }

      it "logs from the day it signs up" do
        reply_with("Logged 1h 30m of Coding.")

        expect { post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream }
          .to change(user.entries, :count).by(1)
      end
    end

    it "says when the credits run out and keeps the typed text" do
      create(:agent_request, user:, credits: user.daily_agent_credits)

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("You&#39;ve used today&#39;s credits.")
      assert_select "textarea[name=text]", text: "coded 90 min"
      assert_select "#agent-status .text-danger", text: "0 credits left today"
      expect(DaybookAgent).not_to have_received(:chat)
    end

    it "says so when the AI provider fails" do
      allow(chat).to receive(:ask).and_raise(RubyLLM::OverloadedError)

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Accru AI isn&#39;t available right now.")
    end

    it "says so when the AI provider times out" do
      allow(chat).to receive(:ask).and_raise(Faraday::TimeoutError)

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Accru AI isn&#39;t available right now.")
    end

    it "warns and refreshes when the AI fails after logging something" do
      allow(chat).to receive(:ask) do
        chat.tools[:log_entry].call(tracker_key: tracker.key, data: { "duration" => 90 })
        raise RubyLLM::OverloadedError
      end

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Updated Coding, then Accru AI stopped.",
        "is-error", 'action="refresh"')
    end

    it "doesn't ask the AI about a blank message" do
      post agent_path, params: { text: "   " }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Type what should be logged.")
      expect(DaybookAgent).not_to have_received(:chat)
      expect(user.agent_requests).to be_empty
    end

    it "is not found while Accru AI is off" do
      user.update!(ai_provider: nil)

      post agent_path, params: { text: "coded 90 min" }, headers: turbo_stream

      expect(response).to have_http_status(:not_found)
      expect(DaybookAgent).not_to have_received(:chat)
    end
  end

  describe "GET /chats" do
    it "lists the user's chats with the panel to open them in" do
      conversation = create(:agent_request, user:, message: "slept at 11:40",
        reply: "What time did you wake up?", asked: true)
      create(:agent_request, message: "not mine")

      get chats_path

      expect(response).to have_http_status(:ok)
      assert_select ".app-nav .nav-link[aria-current=page]", text: "Chats"
      assert_select ".db-list .list-group-item.is-selected a[href=?][data-turbo-stream]",
        chat_path(conversation),
        text: /slept at 11:40.*What time did you wake up\?.*Waiting for your answer/m
      assert_select ".db-card-group .db-list .list-group-item", count: 1
      assert_select "#agent-panel"
    end

    it "opens today's chats and collapses earlier days" do
      create(:agent_request, user:, message: "ran 5k")
      create(:agent_request, user:, message: "read 20 pages", created_at: 1.day.ago)

      get chats_path

      assert_select "details.db-card-group[open]", count: 1 do
        assert_select "summary", text: /Today/
      end
      assert_select "details.db-card-group:not([open])", count: 1 do
        assert_select "summary", text: /Yesterday/
      end
    end

    it "says when there are no chats yet" do
      get chats_path

      expect(response.body).to include("No chats yet")
    end

    it "offers Settings → Accru AI while Accru AI is off" do
      user.update!(ai_provider: nil)

      get chats_path

      expect(response).to have_http_status(:ok)
      assert_select "a[href=?]", settings_ai_path, text: "Turn on in Settings"
      assert_select "#agent-panel", count: 0
    end

    context "for a new no-email account" do
      let(:user) { create(:user, :no_email, ai_provider: "anthropic") }

      it "shows Chats from the day it signs up" do
        get chats_path

        assert_select "#agent-panel"
      end
    end
  end

  describe "GET /chats/:id" do
    let(:conversation) do
      create(:agent_request, user:, message: "slept at 11:40", reply: "What time did you wake up?",
        asked: true)
    end

    it "opens a waiting chat in the panel so it can be answered" do
      get chat_path(conversation), headers: turbo_stream

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="update" target="agent-messages"',
        "slept at 11:40", "What time did you wake up?", "Picked up where you left off.")
      assert_select ".agent-chat-start[data-agent-panel-target=loaded]"
      assert_select "input[name=conversation_id][value=?]", conversation.id.to_s
      assert_select "textarea[name=text][placeholder=?]", "Your answer…"
    end

    it "shows a finished chat with its entries and starts a new one from the composer" do
      answer = create(:agent_request, user:, conversation:, message: "7:10",
        reply: "Logged Coding.")
      create(:entry, tracker_subscription: user.tracker_subscriptions.sole,
        data: { duration: 90 }, source: "agent", source_id: answer.id)

      get chat_path(conversation), headers: turbo_stream

      expect(response.body).to include("7:10", "Logged Coding.", "Coding · 1h 30m",
        "This chat is finished.")
      assert_select "input[name=conversation_id]:not([value])"
    end

    it "sends a direct visit to the Chats page" do
      get chat_path(conversation)

      expect(response).to redirect_to(chats_path)
    end

    it "is not found for someone else's chat" do
      get chat_path(create(:agent_request, message: "not mine")), headers: turbo_stream

      expect(response).to have_http_status(:not_found)
    end
  end
end
