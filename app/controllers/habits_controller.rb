class HabitsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    if authenticated?
      @week = Habits::Week.call(user: Current.user, week_of: week_param || Date.current)
    else
      render "marketing/show", layout: "marketing"
    end
  end

  private
    def week_param
      Date.iso8601(params[:week]) if params[:week].is_a?(String)
    rescue Date::Error
      nil
    end
end
