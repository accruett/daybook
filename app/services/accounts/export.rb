module Accounts
  class Export
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      {
        exported_at: Time.current,
        account: @user.slice(:name, :email_address, :username, :email_confirmed_at,
          :ai_provider, :reminders_on, :last_active_at, :getting_started, :created_at),
        trackers: @user.tracker_subscriptions.includes(:tracker).order(:id)
          .map { |subscription| tracker(subscription) },
        entries: @user.entries.includes(:tracker).order(:logged_on, :created_at)
          .map { |entry| entry(entry) },
        budgets: @user.budgets.order(:month)
          .map { |budget| budget(budget) },
        devices: @user.sessions.order(:created_at).map { |session| device(session) },
        connected_apps: Doorkeeper::Application.authorized_for(@user).order(:name)
          .map { |application| connected_app(application) },
        tell_daybook_requests: @user.agent_requests.order(:created_at)
          .map do |request|
            request.slice(
              :id, :conversation_id, :created_at, :provider, :credits, :message,
              :reply, :asked
            )
          end,
        recovery_codes: @user.recovery_codes.order(:id)
          .map { |code| code.slice(:created_at, :used_at) }
      }
    end

    private
      def tracker(subscription)
        tracker = subscription.tracker
        exported = { key: tracker.key, name: tracker.name, section: tracker.section,
          built_in: tracker.built_in?, active: subscription.active,
          started_on: subscription.started_on }

        if tracker.built_in?
          exported
        else
          exported.merge(fields: tracker.fields)
        end
      end

      def entry(entry)
        { tracker_key: entry.tracker.key, logged_on: entry.logged_on, data: entry.data,
          note: entry.note, source: entry.source, source_id: entry.source_id,
          created_at: entry.created_at, updated_at: entry.updated_at }
      end

      def budget(budget)
        { month: budget.month, amount: budget.amount.to_f,
          categories: budget.categories }
      end

      def device(session)
        { device_name: session.device_name, ip_address: session.ip_address,
          signed_in_at: session.created_at, last_used_at: session.updated_at }
      end

      def connected_app(application)
        { name: application.name, connected_at: @user.connected_at(application) }
      end
  end
end
