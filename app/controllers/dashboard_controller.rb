class DashboardController < ApplicationController
  def show
    @week = Trackers::Week.call(user: Current.user, week_of: week_param || Date.current)
  end

  private
    def week_param
      Date.iso8601(params[:week]) if params[:week].is_a?(String)
    rescue Date::Error
      nil
    end
end
