class AdminController < ApplicationController
  layout "admin"

  before_action :require_admin

  private
    def require_admin
      head :not_found unless Current.user.is_admin?
    end
end
