module Evals
  class Score
    def self.call(eval_case:, result:)
      new(eval_case:, result:).call
    end

    def initialize(eval_case:, result:)
      @eval_case = eval_case
      @result = result
    end

    def call
      expected = comparable(@eval_case[:after])
      actual = comparable(@result[:entries])
      missing = without(expected, actual)
      unexpected = without(actual, expected)
      asked_correctly = @result[:asked] == @eval_case[:asked]

      {
        passed: missing.empty? && unexpected.empty? && asked_correctly,
        missing:, unexpected:, asked_correctly:
      }
    end

    private

    def comparable(entries)
      entries.map do |entry|
        {
          "tracker" => entry["tracker"], "logged_on" => entry["logged_on"],
          "data" => entry["data"].except(*@eval_case[:ignore]), "note" => entry["note"]
        }
      end
    end

    def without(entries, others)
      left = entries.dup
      others.each do |other|
        index = left.index(other)
        left.delete_at(index) if index
      end
      left
    end
  end
end
