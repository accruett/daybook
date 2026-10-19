namespace :accounts do
  desc "Delete no-email accounts unused for 6 months, and no-email signups left unfinished"
  task delete_abandoned: :environment do
    Accounts::DeleteAbandoned.call
  end
end
