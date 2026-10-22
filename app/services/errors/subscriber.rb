module Errors
  class Subscriber
    def report(error, handled:, severity:, context:, source: nil)
      return if handled

      Report.call(error, source:, context:)
    end
  end
end
