module TrackersHelper
  # Title and hint for each section on Manage trackers, in display order.
  SECTIONS = {
    "habit" => [ "Habits", "These show on your Today page." ],
    "money" => [ "Money", "These show on the Money page, not Today." ]
  }.freeze

  # Tinted icon tile for a tracker, e.g. a violet moon for Sleep.
  def tracker_icon(tracker)
    tag.span(class: [ "tracker-icon", "tint-#{tracker.color}" ], "aria-hidden": "true") do
      tag.i(class: "bi bi-#{tracker.icon}")
    end
  end

  def week_cell_label(tracker, cell)
    state = {
      logged: "logged", missed: "missed", today: "not logged yet",
      future: "upcoming", before_start: "not tracked yet"
    }.fetch(cell.state)
    label = "#{tracker.name}, #{l(cell.date, format: "%a %-d %b")}: #{state}"
    cell.loggable && cell.state != :logged ? "#{label}. Add an entry" : label
  end

  def week_range_label(week)
    if week.starts_on.month == week.ends_on.month
      "#{week.starts_on.day}–#{l(week.ends_on, format: "%-d %b")}"
    else
      "#{l(week.starts_on, format: "%-d %b")} – #{l(week.ends_on, format: "%-d %b")}"
    end
  end
end
