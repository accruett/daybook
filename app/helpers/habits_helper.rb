module HabitsHelper
  def week_cell_label(tracker, day)
    state = {
      logged: "logged", missed: "missed", today: "not logged yet",
      future: "upcoming", before_start: "not tracked yet"
    }.fetch(day[:state])
    label = "#{tracker.name}, #{l(day[:date], format: "%a %-d %b")}: #{state}"
    day[:loggable] && day[:state] != :logged ? "#{label}. Add an entry" : label
  end

  def week_change(change, amount)
    tag.div(class: "db-meta") do
      if change.zero?
        "Same as last week"
      else
        direction = change.positive? ? "up" : "down"
        arrow = tag.i(class: "bi bi-arrow-#{direction}-short", role: "img",
          "aria-label": direction.capitalize)
        safe_join([ arrow, " #{amount} vs last week" ])
      end
    end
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
