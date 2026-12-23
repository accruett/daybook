module Evals
  class LoadCases
    DEFAULTS = { "before" => [], "asked" => false, "ignore" => [] }.freeze

    def self.call
      yaml = ERB.new(Rails.root.join("evals/cases.yml").read).result
      YAML.safe_load(yaml).map { |eval_case| DEFAULTS.merge(eval_case).symbolize_keys }
    end
  end
end
