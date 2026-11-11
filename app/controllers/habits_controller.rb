class HabitsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    if authenticated?
      @week = Habits::Week.call(user: Current.user, week_of: week_param || Date.current)
      if @week[:trackers].any?
        @report = Habits::WeekReport.call(user: Current.user, days: @week[:days])
      end
      @getting_started = Habits::GettingStarted.call(user: Current.user) if @week[:current]
    else
      @trackers = Tracker.built_in.habit.ordered + Tracker.built_in.finance.ordered
      respond_to do |format|
        format.html { render "marketing/show", layout: "marketing" }
      end
    end
  end

  def skip_getting_started
    Habits::SkipGettingStarted.call(user: Current.user)
    redirect_to root_path, status: :see_other
  end

  def skip_getting_started_step
    if Habits::SkipGettingStarted.call(user: Current.user, step: params[:step])
      redirect_to root_path, status: :see_other
    else
      head :not_found
    end
  end

  private
    def week_param
      Date.iso8601(params[:week]) if params[:week].is_a?(String)
    rescue Date::Error
      nil
    end
end
