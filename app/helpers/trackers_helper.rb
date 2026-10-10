module TrackersHelper
  # Tinted icon tile for a tracker, e.g. a violet moon for Sleep.
  def tracker_icon(tracker)
    tag.span(class: [ "tracker-icon", "tint-#{tracker.color}" ], "aria-hidden": "true") do
      tag.i(class: "bi bi-#{tracker.icon}")
    end
  end

  def week_cell_label(tracker, day)
    state = {
      logged: "logged", missed: "missed", today: "not logged yet",
      future: "upcoming", before_start: "not tracked yet"
    }.fetch(day[:state])
    label = "#{tracker.name}, #{l(day[:date], format: "%a %-d %b")}: #{state}"
    day[:loggable] && day[:state] != :logged ? "#{label}. Add an entry" : label
  end

  def week_range_label(week)
    first, last = week[:days].first, week[:days].last

    if first.month == last.month
      "#{first.day}–#{l(last, format: "%-d %b")}"
    else
      "#{l(first, format: "%-d %b")} – #{l(last, format: "%-d %b")}"
    end
  end
end
