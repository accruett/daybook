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
