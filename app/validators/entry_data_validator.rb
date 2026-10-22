class EntryDataValidator < ActiveModel::EachValidator
  TEXT_MAX = 500
  TIME_FORMAT = /\A([01]\d|2[0-3]):[0-5]\d\z/
  UTC_OFFSET = /(Z|[+-]\d{2}:\d{2})\z/

  def self.amount?(value)
    value.is_a?(Numeric) && value.positive? && (value.to_d * 100).frac.zero?
  end

  def validate_each(record, attribute, data)
    unless data.is_a?(Hash)
      record.errors.add(attribute, "must be an object")
      return
    end
    return if record.tracker_subscription.nil?

    fields = record.tracker.fields
    fields.each do |field|
      message = field_error(field, data[field["key"]])
      record.errors.add(:"#{attribute}.#{field["key"]}", message) if message
    end

    unknown = data.keys - fields.map { |field| field["key"] }
    record.errors.add(attribute, "has unknown fields: #{unknown.join(", ")}") if unknown.any?
  end

  private

  def field_error(field, value)
    if value.nil? || value == ""
      return field["required"] ? "can't be blank" : nil
    end

    case field["type"]
    when "duration"
      "must be a number of minutes" unless value.is_a?(Integer) && value.between?(1, 24 * 60)
    when "number"
      "must be a number" unless value.is_a?(Numeric)
    when "money"
      "must be an amount above 0" unless self.class.amount?(value)
    when "time"
      "must be a time like 06:30" unless value.is_a?(String) && value.match?(TIME_FORMAT)
    when "datetime"
      "must be a date and time" unless iso8601?(value)
    when "choice"
      "must be one of #{field["options"].join(", ")}" unless field["options"].include?(value)
    when "text"
      "is too long" unless value.is_a?(String) && value.length <= TEXT_MAX
    else
      "can't be logged yet"
    end
  end

  def iso8601?(value)
    value.is_a?(String) && value.match?(UTC_OFFSET) && Time.iso8601(value)
  rescue ArgumentError
    false
  end
end
