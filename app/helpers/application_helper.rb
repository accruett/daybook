module ApplicationHelper
  FLASH_CLASSES = {
    "notice" => "alert-success", "success" => "alert-success",
    "alert" => "alert-danger", "error" => "alert-danger",
    "warning" => "alert-warning"
  }.freeze

  def flash_class(type)
    FLASH_CLASSES.fetch(type.to_s, "alert-info")
  end

  def field_class(record, attribute)
    class_names("form-control", "is-invalid": record&.errors&.include?(attribute))
  end

  def field_error(record, attribute)
    return unless record&.errors&.include?(attribute)

    tag.div(record.errors.full_messages_for(attribute).to_sentence, class: "invalid-feedback")
  end
end
