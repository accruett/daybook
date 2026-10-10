module Trackers
  # The signed-in user's subscription to one tracker: create switches it on, destroy off.
  class SubscriptionsController < ApplicationController
    before_action :set_tracker

    def create
      Trackers::Subscribe.call(user: Current.user, tracker: @tracker)
      redirect_to trackers_path, notice: "#{@tracker.name} is on."
    end

    def destroy
      Trackers::Unsubscribe.call(user: Current.user, tracker: @tracker)
      redirect_to trackers_path, notice: "#{@tracker.name} is off. Your entries are kept."
    end

    private
      def set_tracker
        @tracker = Tracker.available_to(Current.user).habit.find(params[:tracker_id])
      end
  end
end
