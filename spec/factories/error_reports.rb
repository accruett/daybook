# == Schema Information
#
# Table name: error_reports
# Database name: primary
#
#  id              :bigint           not null, primary key
#  backtrace       :text
#  context         :jsonb            not null
#  exception_class :string           not null
#  fingerprint     :string           not null
#  first_seen_at   :datetime         not null
#  last_seen_at    :datetime         not null
#  notified_at     :datetime
#  occurrences     :integer          default(1), not null
#  source          :string
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#
# Indexes
#
#  index_error_reports_on_fingerprint   (fingerprint) UNIQUE
#  index_error_reports_on_last_seen_at  (last_seen_at)
#
FactoryBot.define do
  factory :error_report do
    sequence(:fingerprint) { |n| "fingerprint-#{n}" }
    exception_class { "NoMethodError" }
    backtrace { "app/models/entry.rb:10:in 'save'" }
    source { "application.action_dispatch" }
    context { { "action" => "entries#create" } }
    first_seen_at { Time.current }
    last_seen_at { Time.current }
  end
end
