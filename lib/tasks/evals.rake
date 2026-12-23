namespace :evals do
  desc "Score Accru AI on evals/cases.yml with real, paid AI calls (PROVIDER, RUNS, CASE)"
  task run: :environment do
    provider = ENV.fetch("PROVIDER", "anthropic")
    model = AgentRequest::PROVIDERS.fetch(provider)[:model]
    runs = ENV.fetch("RUNS", 3).to_i
    cases = Evals::LoadCases.call
    cases = cases.select { |eval_case| eval_case[:id] == ENV["CASE"] } if ENV["CASE"]
    abort "No case has id #{ENV["CASE"]}." if cases.empty?

    results = cases.flat_map do |eval_case|
      (1..runs).map do |run|
        result = Evals::RunCase.call(eval_case:, provider:)
        score = Evals::Score.call(eval_case:, result:)

        if result[:error]
          puts "ERROR #{eval_case[:id]} (run #{run}): #{result[:error]}"
        elsif score[:passed]
          puts "pass  #{eval_case[:id]} (run #{run})"
        else
          puts "FAIL  #{eval_case[:id]} (run #{run}): #{score.except(:passed).to_json}"
        end

        { id: eval_case[:id], group: eval_case[:group], run:, **result, **score }
      end
    end

    report = Evals::Report.call(results)
    path = Rails.root.join("tmp/evals/#{Time.current.strftime("%Y%m%d-%H%M%S")}-#{provider}.json")
    path.dirname.mkpath
    path.write(JSON.pretty_generate(provider:, model:, report:, results:))

    puts "", "#{model}: #{report[:passed]} of #{report[:scored]} runs passed"
    report[:groups].each do |group, totals|
      puts "  #{group.ljust(10)} #{totals[:passed]} of #{totals[:scored]}"
    end
    puts "Unsteady: #{report[:unsteady].join(", ")}" if report[:unsteady].any?
    puts "API errors, not scored: #{report[:errors]}" if report[:errors].positive?
    puts "Cost $#{report[:cost].round(4)}, #{report[:average_seconds]}s a run on average"
    puts "Details: #{path.relative_path_from(Rails.root)}"
  end
end
