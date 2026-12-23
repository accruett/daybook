module Evals
  class Report
    def self.call(results)
      scored = results.select { |result| result[:error].nil? }
      groups = scored.group_by { |result| result[:group] }
      unsteady = scored.group_by { |result| result[:id] }.select do |_id, runs|
        runs.map { |run| run[:passed] }.uniq.size > 1
      end

      {
        **totals(scored),
        errors: results.size - scored.size,
        cost: results.sum { |result| result[:cost] },
        average_seconds: (results.sum { |result| result[:seconds] } / results.size).round(1),
        groups: groups.transform_values { |runs| totals(runs) },
        unsteady: unsteady.keys
      }
    end

    def self.totals(runs)
      { passed: runs.count { |run| run[:passed] }, scored: runs.size }
    end
    private_class_method :totals
  end
end
