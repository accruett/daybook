module Settings
  class NotificationsController < ApplicationController
    allow_unauthenticated_access only: %i[ unsubscribe confirm_unsubscribe ]
    skip_forgery_protection only: :confirm_unsubscribe
    before_action :set_user_from_token, only: %i[ unsubscribe confirm_unsubscribe ]

    def show
      @schedule = Reminders::Schedule.call(user: Current.user)
    end

    def update
      return head :not_found unless Current.user.email_address?

      reminders_on = params.expect(user: :reminders_on)[:reminders_on] == "true"
      Current.user.update!(reminders_on:)

      redirect_to settings_notifications_path,
        notice: reminders_on ? "Reminder emails are on." : "Reminder emails are off."
    end

    def unsubscribe
      render layout: "auth", status: @user ? :ok : :not_found
    end

    def confirm_unsubscribe
      if @user
        @user.update!(reminders_on: false)
        render :unsubscribed, layout: "auth"
      else
        render :unsubscribe, layout: "auth", status: :not_found
      end
    end

    private
      def set_user_from_token
        @user = User.find_by_token_for(:reminders_unsubscribe, params[:token].to_s)
      end
  end
end
