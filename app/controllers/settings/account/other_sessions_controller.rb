module Settings
  module Account
    class OtherSessionsController < ApplicationController
      def destroy
        Current.user.sessions.where.not(id: Current.session.id).destroy_all

        redirect_to settings_account_path, status: :see_other,
          notice: "Signed out of your other devices."
      end
    end
  end
end
