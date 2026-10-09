# Checks a tracker's `fields` definition: an array of hashes like
#
#   { "key" => "quality", "label" => "Sleep quality", "type" => "choice",
#     "required" => false, "options" => %w[Poor Okay Good Great] }
#
# Entries will store their values keyed by each field's `key`, so keys must stay stable.
class TrackerFieldsValidator < ActiveModel::EachValidator
  TYPES = %w[ duration time datetime number money text choice ].freeze

  def validate_each(record, attribute, fields)
    unless fields.is_a?(Array)
      record.errors.add(attribute, "must be a list")
      return
    end

    fields.each_with_index do |field, index|
      field_errors(field).each do |message|
        record.errors.add(attribute, "#{index + 1} #{message}")
      end
    end

    keys = fields.filter_map { |field| field["key"] if field.is_a?(Hash) }
    if keys.uniq.size < keys.size
      record.errors.add(attribute, "have duplicate keys")
    end
  end

  private

  def field_errors(field)
    return [ "must be an object" ] unless field.is_a?(Hash)

    errors = []
    errors << "key must be snake_case" unless field["key"].to_s.match?(Tracker::KEY_FORMAT)
    errors << "label can't be blank" if field["label"].blank?
    errors << "type must be one of #{TYPES.join(", ")}" unless TYPES.include?(field["type"])
    if field["type"] == "choice" && !valid_options?(field["options"])
      errors << "options must be a non-empty list"
    end
    errors
  end

  def valid_options?(options)
    options.is_a?(Array) && options.any? && options.all?(String)
  end
end
