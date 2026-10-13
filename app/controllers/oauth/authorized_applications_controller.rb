module Oauth
  class AuthorizedApplicationsController < ApplicationController
    def index
      @applications = Doorkeeper::Application.authorized_for(Current.user).order(:name)
    end

    def destroy
      application = Doorkeeper::Application.authorized_for(Current.user).find(params[:id])
      Doorkeeper::Application.revoke_tokens_and_grants_for(application.id, Current.user)

      redirect_to oauth_authorized_applications_path, status: :see_other,
        notice: "#{application.name} disconnected."
    end
  end
end
