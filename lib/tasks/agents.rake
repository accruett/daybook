namespace :agents do
  desc "Clear Ask AI conversations older than 30 days, keeping their usage"
  task cleanup: :environment do
    Agents::Cleanup.call
  end
end
