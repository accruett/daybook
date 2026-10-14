namespace :oauth do
  desc "Delete revoked and expired OAuth tokens and grants, and clients that were never authorized"
  task cleanup: :environment do
    Oauth::Cleanup.call
  end

  desc "Email users whose AI app connections expire tomorrow"
  task notify_expiring: :environment do
    ActiveJob::Base.queue_adapter = :inline
    Oauth::NotifyExpiringConnections.call
  end
end
