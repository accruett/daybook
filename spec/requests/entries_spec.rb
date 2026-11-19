require "rails_helper"

RSpec.describe "Entries", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) { create(:tracker, name: "Coding") }
  let!(:subscription) do
    create(:tracker_subscription, user: user, tracker: tracker, started_on: Date.new(2026, 10, 5))
  end
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  before { sign_in(user) }

  def entry_params(hours: "1", minutes: "15", note: "Deep work", logged_on: "2026-10-08")
    { tracker_id: tracker.id,
      entry: { logged_on: logged_on, note: note, data: { duration: { hours:, minutes: } } } }
  end

  describe "GET /entries/new" do
    it "renders the form in the modal frame for today by default" do
      get new_entry_path(tracker_id: tracker.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('turbo-frame id="entry_modal"', "Coding",
        "Thursday, 8 October", 'name="entry[data][duration][hours]"')
      assert_select "nav[aria-label='Entry type']", count: 0
    end

    it "renders the form for an earlier day" do
      get new_entry_path(tracker_id: tracker.id, date: "2026-10-06")

      expect(response.body).to include("Tuesday, 6 October")
    end

    it "pages between days, stopping at today and the tracker's start" do
      get new_entry_path(tracker_id: tracker.id)
      assert_select ".pager a[aria-label='Previous day'][href=?]",
        new_entry_path(tracker_id: tracker.id, date: "2026-10-07")
      assert_select ".pager a[aria-label='Next day']", count: 0
      assert_select ".pager .is-disabled[aria-label='Next day']"

      get new_entry_path(tracker_id: tracker.id, date: "2026-10-05")
      assert_select ".pager a[aria-label='Next day'][href=?]",
        new_entry_path(tracker_id: tracker.id, date: "2026-10-06")
      assert_select ".pager a[aria-label='Previous day']", count: 0
    end

    it "is not found for a day that can't be logged" do
      get new_entry_path(tracker_id: tracker.id, date: "2026-10-04")
      expect(response).to have_http_status(:not_found)

      get new_entry_path(tracker_id: tracker.id, date: "2026-10-09")
      expect(response).to have_http_status(:not_found)
    end

    it "is not found for a tracker that's switched off" do
      subscription.update!(active: false)
      get new_entry_path(tracker_id: tracker.id)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /entries" do
    it "logs the entry and refreshes the page" do
      expect { post entries_path, params: entry_params, headers: turbo_stream }
        .to change(subscription.entries, :count).by(1)

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="refresh"')
      expect(response.body).not_to include("request-id")
      expect(subscription.entries.last).to have_attributes(
        logged_on: Date.new(2026, 10, 8), data: { "duration" => 75 }, note: "Deep work",
        source: "web"
      )
    end

    it "appends a notice toast before refreshing the page" do
      post entries_path, params: entry_params, headers: turbo_stream

      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Coding logged\./
    end

    it "responds 422 rather than failing on malformed params" do
      post entries_path, params: { tracker_id: tracker.id, entry: "foo" }
      expect(response).to have_http_status(:unprocessable_content)

      post entries_path, params: { tracker_id: tracker.id, entry: { data: "x" } }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "redirects to Today without Turbo" do
      post entries_path, params: entry_params

      expect(response).to redirect_to(root_path)
    end

    it "re-renders the form with errors when invalid" do
      params = entry_params(hours: "", minutes: "")

      expect { post entries_path, params:, headers: turbo_stream }.not_to change(Entry, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("is-invalid", "Duration can&#39;t be blank")
    end

    it "rejects a day before the tracker started" do
      post entries_path, params: entry_params(logged_on: "2026-10-01"), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("isn&#39;t a day you can log")
    end

    it "is not found for another user's tracker subscription" do
      other = create(:tracker_subscription, started_on: Date.new(2026, 10, 1))

      post entries_path, params: entry_params.merge(tracker_id: other.tracker_id)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "finance" do
    let(:expense) do
      create(:tracker, :finance, key: "expense", name: "Expense", fields: [
        { key: "amount", label: "Amount", type: "money", required: true },
        { key: "category", label: "Category", type: "choice", required: true,
          options: %w[ Food Rent ] }
      ])
    end
    let!(:money) { create(:tracker_subscription, user: user, tracker: expense) }

    def expense_params(logged_on: "2026-09-30", amount: "250")
      { tracker_id: expense.id,
        entry: { logged_on:, data: { amount:, category: "Food" } } }
    end

    it "renders the form with a date picker and a rupee amount" do
      get new_entry_path(tracker_id: expense.id, date: "2026-09-30")

      expect(response).to have_http_status(:ok)
      assert_select "input[type=date][name='entry[logged_on]'][value='2026-09-30']"
      assert_select ".input-group-text", text: "₹"
      assert_select "input[type=number][name='entry[data][amount]']"
    end

    it "switches between finance types, keeping the date" do
      income = create(:tracker, :finance, key: "income", name: "Income", position: 0)
      create(:tracker_subscription, user: user, tracker: income)

      get new_entry_path(tracker_id: expense.id, date: "2026-09-30")

      assert_select "#entry-modal-title", text: "Add entry"
      assert_select "nav[aria-label='Entry type'] a[aria-current=page]", text: /Expense/
      assert_select "nav[aria-label='Entry type'] a[href=?]",
        new_entry_path(tracker_id: income.id, date: "2026-09-30"), text: /Income/
    end

    it "logs an entry on a day before finance was switched on" do
      expect { post entries_path, params: expense_params, headers: turbo_stream }
        .to change(money.entries, :count).by(1)

      expect(money.entries.last).to have_attributes(
        logged_on: Date.new(2026, 9, 30), data: { "amount" => 250, "category" => "Food" }
      )
      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Expense logged\./
    end

    it "rejects a future day on the date field" do
      post entries_path, params: expense_params(logged_on: "2026-10-09"), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "input[type=date].is-invalid"
      assert_select ".invalid-feedback", text: /isn't a day you can log/
    end

    it "changes an entry's amount and category" do
      entry = create(:entry, tracker_subscription: money, logged_on: Date.new(2026, 9, 30),
        data: { amount: 250, category: "Food" })

      patch entry_path(entry), headers: turbo_stream, params: { entry: {
        logged_on: "2026-09-30", data: { amount: "300", category: "Rent" } } }

      expect(entry.reload.data).to eq("amount" => 300, "category" => "Rent")
      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Entry updated\./
    end

    it "deletes an entry" do
      entry = create(:entry, tracker_subscription: money, logged_on: Date.new(2026, 9, 30),
        data: { amount: 250, category: "Food" })

      expect { delete entry_path(entry), headers: turbo_stream }
        .to change(money.entries, :count).by(-1)
      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Entry deleted\./
    end

    it "is not found when finance is off" do
      money.update!(active: false)

      get new_entry_path(tracker_id: expense.id)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "editing" do
    let!(:entry) do
      create(:entry, tracker_subscription: subscription, data: { duration: 75 }, note: "Old")
    end

    it "renders the form with the saved values" do
      get edit_entry_path(entry)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('value="1"', 'value="15"', "Old")
    end

    it "updates the entry and refreshes the page" do
      patch entry_path(entry), params: entry_params(hours: "2", minutes: "0", note: "New"),
        headers: turbo_stream

      expect(response.body).to include('action="refresh"')
      expect(entry.reload).to have_attributes(data: { "duration" => 120 }, note: "New")
    end

    it "appends a notice toast before refreshing the page" do
      patch entry_path(entry), params: entry_params, headers: turbo_stream

      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Entry updated\./
    end

    it "re-renders the form with errors when invalid" do
      patch entry_path(entry), params: entry_params(hours: "", minutes: ""), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(entry.reload.data).to eq("duration" => 75)
    end

    it "moves the entry to another day" do
      patch entry_path(entry), params: entry_params(logged_on: "2026-10-06"), headers: turbo_stream

      expect(response.body).to include('action="refresh"')
      expect(entry.reload.logged_on).to eq(Date.new(2026, 10, 6))
    end

    it "re-renders the form when the new day can't be logged" do
      patch entry_path(entry), params: entry_params(logged_on: "2026-10-04"), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      assert_select ".invalid-feedback", text: /isn't a day you can log/
      expect(entry.reload.logged_on).to eq(Date.new(2026, 10, 8))
    end

    it "re-renders the form when the day is blank" do
      patch entry_path(entry), params: entry_params(logged_on: ""), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(entry.reload.logged_on).to eq(Date.new(2026, 10, 8))
    end

    it "keeps the day when the form sends none" do
      patch entry_path(entry), headers: turbo_stream,
        params: { entry: { note: "New", data: { duration: { hours: "1", minutes: "0" } } } }

      expect(entry.reload).to have_attributes(logged_on: Date.new(2026, 10, 8), note: "New")
    end

    it "is not found for another user's entry" do
      other = create(:entry)

      get edit_entry_path(other)
      expect(response).to have_http_status(:not_found)

      patch entry_path(other), params: entry_params
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "sleep times" do
    let(:tracker) do
      create(:tracker, name: "Sleep", fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
    end

    it "asks for times only and builds the datetimes from the logged day" do
      get new_entry_path(tracker_id: tracker.id)
      assert_select "input[type=time][name='entry[data][slept_at]']"
      assert_select "input[type=time][name='entry[data][woke_at]']"

      post entries_path, headers: turbo_stream, params: { tracker_id: tracker.id, entry: {
        logged_on: "2026-10-08", data: { slept_at: "23:00", woke_at: "06:30" } } }

      expect(subscription.entries.last.data).to eq(
        "slept_at" => "2026-10-07T23:00:00+05:30", "woke_at" => "2026-10-08T06:30:00+05:30"
      )
    end

    it "keeps the times when the form comes back with an error" do
      post entries_path, params: { tracker_id: tracker.id, entry: {
        logged_on: "2026-10-08", data: { slept_at: "23:00" } } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "input[name='entry[data][slept_at]'][value='23:00']"
    end

    it "shows no pager when editing, and saving keeps the entry on its day" do
      entry = create(:entry, tracker_subscription: subscription, logged_on: "2026-10-06",
        data: { slept_at: "2026-10-05T22:00:00+05:30", woke_at: "2026-10-06T06:00:00+05:30" })

      get edit_entry_path(entry)
      assert_select ".pager", count: 0
      assert_select "input[type=date][name='entry[logged_on]'][value='2026-10-06']"
      assert_select "input[name='entry[data][slept_at]'][value='22:00']"

      patch entry_path(entry), headers: turbo_stream, params: { entry: {
        logged_on: "2026-10-06", data: { slept_at: "22:30", woke_at: "06:00" } } }

      expect(entry.reload.data).to eq(
        "slept_at" => "2026-10-05T22:30:00+05:30", "woke_at" => "2026-10-06T06:00:00+05:30"
      )
    end
  end

  describe "moving a sleep to another day" do
    let(:tracker) do
      create(:tracker, name: "Sleep", fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
    end

    it "puts its times on the new day" do
      entry = create(:entry, tracker_subscription: subscription, logged_on: "2026-10-07",
        data: { slept_at: "2026-10-06T23:00:00+05:30", woke_at: "2026-10-07T06:30:00+05:30" })

      patch entry_path(entry), headers: turbo_stream, params: { entry: {
        logged_on: "2026-10-06", data: { slept_at: "23:00", woke_at: "06:30" } } }

      expect(entry.reload).to have_attributes(logged_on: Date.new(2026, 10, 6), data: {
        "slept_at" => "2026-10-05T23:00:00+05:30", "woke_at" => "2026-10-06T06:30:00+05:30"
      })
    end
  end

  describe "moving a sleep logged on its bedtime's day" do
    let(:tracker) do
      create(:tracker, name: "Sleep", fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
    end

    it "moves its times by the same number of days" do
      entry = create(:entry, tracker_subscription: subscription, logged_on: "2026-10-07",
        data: { slept_at: "2026-10-07T23:00:00+05:30", woke_at: "2026-10-08T06:30:00+05:30" })

      patch entry_path(entry), headers: turbo_stream, params: { entry: {
        logged_on: "2026-10-06", data: { slept_at: "23:00", woke_at: "06:30" } } }

      expect(entry.reload).to have_attributes(logged_on: Date.new(2026, 10, 6), data: {
        "slept_at" => "2026-10-06T23:00:00+05:30", "woke_at" => "2026-10-07T06:30:00+05:30"
      })
    end
  end

  describe "editing only the note of a sleep logged on its bedtime's day" do
    let(:tracker) do
      create(:tracker, name: "Sleep", fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
    end

    it "keeps the stored dates" do
      data = { "slept_at" => "2026-10-06T23:00:00+05:30",
               "woke_at" => "2026-10-07T06:30:00+05:30" }
      entry = create(:entry, tracker_subscription: subscription, logged_on: "2026-10-06", data:)

      patch entry_path(entry), headers: turbo_stream, params: { entry: { logged_on: "2026-10-06",
        note: "Woke once", data: { slept_at: "23:00", woke_at: "06:30" } } }

      expect(entry.reload).to have_attributes(data:, note: "Woke once")
    end
  end

  describe "viewing" do
    let(:tracker) do
      create(:tracker, name: "Sleep", fields: [
        { key: "slept_at", label: "Slept at", type: "datetime", required: true },
        { key: "quality", label: "Quality", type: "text", required: false },
        { key: "naps", label: "Naps", type: "number", required: false }
      ])
    end
    let!(:entry) do
      create(:entry, tracker_subscription: subscription, note: "Woke once",
        data: { slept_at: "2026-10-07T23:10:00+05:30",
                quality: "#{"Deep sleep " * 6}until the alarm" })
    end

    it "shows every field in full, the note and links to edit and delete" do
      get entry_path(entry)

      expect(response).to have_http_status(:ok)
      assert_select "turbo-frame#entry_modal" do
        assert_select "#entry-modal-title", text: /Sleep\s+Thursday, 8 October/
        assert_select "dt" do |terms|
          expect(terms.map(&:text)).to eq([ "Slept at", "Quality", "Naps", "Note" ])
        end
        assert_select "dd" do |values|
          expect(values.map(&:text))
            .to eq([ "7 Oct, 23:10", "#{"Deep sleep " * 6}until the alarm", "—", "Woke once" ])
        end
        assert_select "a[href=?]", edit_entry_path(entry), text: "Edit"
        assert_select "form[action=?][data-turbo-confirm] button", entry_path(entry),
          text: /Delete/
      end
    end

    it "is not found for another user's entry" do
      get entry_path(create(:entry))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "deleting" do
    let!(:entry) { create(:entry, tracker_subscription: subscription) }

    it "deletes the entry, appends a notice and refreshes the page" do
      expect { delete entry_path(entry), headers: turbo_stream }
        .to change(Entry, :count).by(-1)

      expect(response.body).to include('action="refresh"')
      assert_select "turbo-stream[action=append][target=toasts] .toast[role=status]",
        text: /Entry deleted\./
    end

    it "is not found for another user's entry" do
      other = create(:entry)

      expect { delete entry_path(other) }.not_to change(Entry, :count)
      expect(response).to have_http_status(:not_found)
    end
  end
end
