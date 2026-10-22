module Settings
  module Account
    class SessionsController < ApplicationController
      def destroy
        other_session = Current.user.sessions.where.not(id: Current.session.id).find(params[:id])
        other_session.destroy

        redirect_to settings_account_path, status: :see_other,
          notice: "Signed out of #{other_session.device_name}."
      end
    end
  end
end
