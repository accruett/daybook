namespace :errors do
  desc "Delete error reports not seen for 30 days"
  task cleanup: :environment do
    Errors::Cleanup.call
  end
end
