namespace :oauth do
  desc "Delete revoked and expired OAuth tokens and grants, and clients that were never authorized"
  task cleanup: :environment do
    Oauth::Cleanup.call
  end
end
