namespace :backups do
  desc "Dump the primary database to S3"
  task dump: :environment do
    puts "Uploaded #{Backups::Dump.call}"
  end
end
