module EntriesHelper
  def format_duration(minutes)
    hours, minutes = minutes.divmod(60)
    [ ("#{hours}h" if hours.positive?), ("#{minutes}m" if minutes.positive? || hours.zero?) ]
      .compact.join(" ")
  end

  def entry_summary(entry, tracker)
    entry_parts(entry, tracker).join(" · ").presence || "Logged"
  end

  def entry_parts(entry, tracker)
    datetimes, others = tracker.fields.partition { |field| field["type"] == "datetime" }
    parts = datetime_parts(datetimes.map { |field| entry_time(entry, field) })
    parts += others.map { |field| entry_value(field, entry.data[field["key"]]) }
    parts.compact_blank
  end

  def entry_field_value(entry, field)
    value = entry.data[field["key"]]
    return if value.blank?

    case field["type"]
    when "datetime" then l(Time.zone.iso8601(value), format: "%-d %b, %H:%M")
    when "money" then rupees(value)
    when "text" then value
    else entry_value(field, value)
    end
  end

  def entry_problems(entry)
    %i[ tracker_subscription logged_on data ]
      .flat_map { |attribute| entry.errors.full_messages_for(attribute) }
  end

  def duration_parts(value)
    case value
    when Integer then value.divmod(60)
    when Hash then value.values_at("hours", "minutes")
    else [ nil, nil ]
    end
  end

  def datetime_local_value(value)
    Time.zone.iso8601(value).strftime("%Y-%m-%dT%H:%M") if value.is_a?(String)
  rescue ArgumentError
    value
  end

  private

  def entry_time(entry, field)
    value = entry.data[field["key"]]
    Time.zone.iso8601(value) if value.present?
  end

  def datetime_parts(times)
    times = times.compact
    return [ times.map { |time| l(time, format: "%H:%M") }.join(", ") ] unless times.size == 2

    from, to = times
    span = "#{l(from, format: "%H:%M")}–#{l(to, format: "%H:%M")}"
    to > from ? [ format_duration(((to - from) / 60).round), span ] : [ span ]
  end

  def entry_value(field, value)
    return if value.blank?

    case field["type"]
    when "duration" then format_duration(value)
    when "number" then number_with_precision(value, precision: 2, strip_insignificant_zeros: true)
    when "text" then truncate(value, length: 40)
    else value.to_s
    end
  end
end
