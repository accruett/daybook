class PrivacyController < ApplicationController
  allow_unauthenticated_access
  skip_before_action :require_saved_recovery_codes
  layout "marketing"

  def show
  end
end
