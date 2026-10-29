class HabitsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    if authenticated?
      @week = Habits::Week.call(user: Current.user, week_of: week_param || Date.current)
    else
      @trackers = Tracker.built_in.habit.ordered + Tracker.built_in.finance.ordered
      respond_to do |format|
        format.html { render "marketing/show", layout: "marketing" }
      end
    end
  end

  private
    def week_param
      Date.iso8601(params[:week]) if params[:week].is_a?(String)
    rescue Date::Error
      nil
    end
end
