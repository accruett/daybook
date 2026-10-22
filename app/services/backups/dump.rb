module Backups
  class Dump
    def self.call
      credentials = Rails.application.credentials.backups!
      database = ActiveRecord::Base.connection_db_config.configuration_hash
      key = "#{database[:database]}/#{Time.current.strftime('%Y-%m-%dT%H%M')}.dump"

      Tempfile.create("daybook-dump") do |file|
        system(postgres_env(database), "pg_dump", "--format=custom", "--lock-wait-timeout=60s",
          "--file", file.path, exception: true)
        uploader(credentials)
          .upload_file(file.path, bucket: credentials[:bucket], key:, if_none_match: "*")
      end

      key
    end

    def self.postgres_env(database)
      {
        "PGHOST" => database[:host],
        "PGPORT" => database[:port]&.to_s,
        "PGUSER" => database[:username],
        "PGPASSWORD" => database[:password],
        "PGDATABASE" => database[:database],
        "PGCONNECT_TIMEOUT" => "10"
      }
    end

    def self.uploader(credentials)
      client = Aws::S3::Client.new(
        region: "ap-south-1",
        access_key_id: credentials[:access_key_id],
        secret_access_key: credentials[:secret_access_key]
      )
      Aws::S3::TransferManager.new(client:)
    end
  end
end
