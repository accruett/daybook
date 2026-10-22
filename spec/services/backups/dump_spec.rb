require "rails_helper"

RSpec.describe Backups::Dump, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:s3) { Aws::S3::Client.new(stub_responses: true) }
  let(:database) { ActiveRecord::Base.connection_db_config.configuration_hash }

  before do
    allow(Rails.application.credentials).to receive(:backups!)
      .and_return(bucket: "daybook-backups", access_key_id: "AKIA", secret_access_key: "secret")
    allow(Aws::S3::Client).to receive(:new).and_return(s3)
    allow(described_class).to receive(:system) do |_env, *args, **|
      File.write(args[args.index("--file") + 1], "dump")
    end
  end

  it "dumps the database with pg_dump" do
    described_class.call

    expect(described_class).to have_received(:system).with(
      hash_including("PGDATABASE" => database[:database], "PGUSER" => database[:username],
        "PGCONNECT_TIMEOUT" => "10"),
      "pg_dump", "--format=custom", "--lock-wait-timeout=60s", "--file", anything,
      exception: true
    )
  end

  it "uploads the dump to S3 under the database name and time" do
    travel_to Time.zone.local(2026, 10, 22, 2, 0) do
      expect(described_class.call).to eq("#{database[:database]}/2026-10-22T0200.dump")
    end

    upload = s3.api_requests.last
    expect(upload[:operation_name]).to eq(:put_object)
    expect(upload[:params])
      .to include(bucket: "daybook-backups", key: "#{database[:database]}/2026-10-22T0200.dump",
        if_none_match: "*")
  end

  it "raises and uploads nothing when pg_dump fails" do
    allow(described_class).to receive(:system).and_raise(RuntimeError, "pg_dump failed")

    expect { described_class.call }.to raise_error(RuntimeError)
    expect(s3.api_requests).to be_empty
  end

  it "raises before dumping when the backups credentials are missing" do
    allow(Rails.application.credentials).to receive(:backups!).and_raise(KeyError)

    expect { described_class.call }.to raise_error(KeyError)
    expect(described_class).not_to have_received(:system)
  end
end
