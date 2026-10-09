class TrackersController < ApplicationController
  def index
    @trackers_by_section = Tracker.available_to(Current.user).ordered.group_by(&:section)
    @active_tracker_ids = Current.user.tracker_subscriptions.active.pluck(:tracker_id).to_set
  end
end
