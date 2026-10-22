module TrackersHelper
  # Tinted icon tile for a tracker, e.g. a violet moon for Sleep.
  def tracker_icon(tracker)
    tag.span(class: [ "db-icon", "tint-#{tracker.color}" ], "aria-hidden": "true") do
      tag.i(class: "bi bi-#{tracker.icon}")
    end
  end
end
