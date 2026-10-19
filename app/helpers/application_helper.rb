module ApplicationHelper
  TOAST_CLASSES = {
    "notice" => "toast-notice", "alert" => "text-bg-danger", "error" => "text-bg-danger"
  }.freeze

  def toast_class(type)
    TOAST_CLASSES.fetch(type.to_s, "text-bg-secondary")
  end

  def theme_choice
    cookies[:theme].presence_in(%w[ light dark ]) || "system"
  end

  def live_announcements
    dismissed_ids = cookies[:dismissed_announcements].to_s.split(",")
    Announcement.live.where.not(id: dismissed_ids).order(:starts_at)
  end

  def connection_expiry(connected_at)
    expires_on = (connected_at + OauthAccessToken::CONNECTION_LIFETIME).to_date
    days_left = (expires_on - Date.current).to_i

    if days_left > 0
      "Expires in #{pluralize(days_left, "day")}"
    elsif days_left == 0
      "Expires today"
    else
      "Expired"
    end
  end

  def theme_color_media(scheme, choice)
    if choice == "system"
      "(prefers-color-scheme: #{scheme})"
    elsif choice == scheme
      "all"
    else
      "not all"
    end
  end

  def field_class(record, attribute)
    class_names("form-control", "is-invalid": record&.errors&.include?(attribute))
  end

  def field_error(record, attribute)
    return unless record&.errors&.include?(attribute)

    tag.div(record.errors.full_messages_for(attribute).to_sentence, class: "invalid-feedback")
  end
end
