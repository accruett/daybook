require "rails_helper"

RSpec.describe Evals::Report, type: :service do
  def result(id, group, passed, error: nil)
    { id:, group:, passed:, error:, cost: 0.25, seconds: 2.0 }
  end

  it "totals the runs, by group too, without scoring API errors" do
    results = [
      result("gym", "simple", true),
      result("gym", "simple", true),
      result("delete-run", "change", true),
      result("delete-run", "change", false),
      result("delete-run", "change", false, error: "RubyLLM::Error: overloaded")
    ]

    expect(described_class.call(results)).to eq(
      passed: 3, scored: 4, errors: 1, cost: 1.25, average_seconds: 2.0,
      groups: {
        "simple" => { passed: 2, scored: 2 },
        "change" => { passed: 1, scored: 2 }
      },
      unsteady: [ "delete-run" ]
    )
  end
end
