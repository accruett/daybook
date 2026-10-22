module Entries
  class CastData
    MAX_NUMBER = 10**15

    def self.call(tracker:, raw:)
      new(tracker:, raw:).call
    end

    def self.number(value)
      return value unless value.is_a?(String)

      number = BigDecimal(value.strip)
      return value unless number.finite? && number.abs < MAX_NUMBER

      number.frac.zero? ? number.to_i : number.to_f
    rescue ArgumentError
      value
    end

    def initialize(tracker:, raw:)
      @fields = tracker.fields
      @raw = raw.to_h.deep_stringify_keys
    end

    def call
      cast = @fields.to_h { |field| [ field["key"], cast(field["type"], @raw[field["key"]]) ] }
      @raw.merge(cast).compact
    end

    private

    def cast(type, value)
      return if value.blank?

      case type
      when "duration" then minutes(value)
      when "number", "money" then self.class.number(value)
      when "datetime" then datetime(value)
      else value.is_a?(String) ? value.strip : value
      end
    rescue ArgumentError
      value
    end

    def minutes(value)
      return value unless value.is_a?(Hash)

      hours, minutes = value.values_at("hours", "minutes")
      return if hours.blank? && minutes.blank?

      integer(hours) * 60 + integer(minutes)
    end

    def integer(value)
      value.blank? ? 0 : Integer(value.to_s, 10)
    end

    def datetime(value)
      return value unless value.is_a?(String)

      Time.zone.iso8601(value.strip).iso8601
    end
  end
end
