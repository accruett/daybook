class TrackersController < ApplicationController
  def index
    @trackers = Tracker.available_to(Current.user).habit.ordered
    @active_tracker_ids = Current.user.tracker_subscriptions.active.pluck(:tracker_id).to_set
    @finance_on = Current.user.finance_on?
  end
end
