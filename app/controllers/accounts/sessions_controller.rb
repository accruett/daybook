module Accounts
  class SessionsController < ApplicationController
    def destroy
      other_session = Current.user.sessions.where.not(id: Current.session.id).find(params[:id])
      other_session.destroy

      redirect_to account_path, status: :see_other,
        notice: "Signed out of #{helpers.device_name(other_session)}."
    end
  end
end
