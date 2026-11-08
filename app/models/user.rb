# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  ai_provider             :string
#  email_address           :string
#  email_confirmed_at      :datetime
#  getting_started         :jsonb            not null
#  is_admin                :boolean          default(FALSE)
#  last_active_at          :datetime
#  name                    :string           not null
#  password_digest         :string           not null
#  recovery_codes_saved_at :datetime
#  reminders_on            :boolean          default(FALSE), not null
#  username                :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
# Indexes
#
#  index_users_on_email_address   (email_address) UNIQUE
#  index_users_on_last_active_at  (last_active_at)
#  index_users_on_username        (username) UNIQUE
#
class User < ApplicationRecord
  FREE_MONTHLY_AGENT_CREDITS = 200
  FREE_DAILY_AGENT_CREDITS = 10
  DISPOSABLE_EMAIL_DOMAINS = YAML.load_file(Rails.root.join("config/disposable_email_domains.yml"))

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :access_grants, class_name: "Doorkeeper::AccessGrant",
    foreign_key: :resource_owner_id, dependent: :delete_all
  has_many :access_tokens, class_name: "OauthAccessToken",
    foreign_key: :resource_owner_id, dependent: :delete_all
  has_many :tracker_subscriptions, dependent: :destroy
  has_many :entries, through: :tracker_subscriptions
  # Trackers this user made; built-in ones have no owner.
  has_many :trackers, dependent: :destroy
  has_many :budgets, dependent: :delete_all
  has_many :agent_requests
  has_many :recovery_codes, dependent: :delete_all

  before_destroy :anonymise_agent_requests

  # Embeds the email and confirmation state, so a link stops working once it's been used
  # or the address changes.
  generates_token_for :email_confirmation, expires_in: 2.days do
    [ email_address, email_confirmed_at ]
  end

  generates_token_for :reminders_unsubscribe

  scope :with_email, -> { where.not(email_address: nil) }
  scope :no_email, -> { where(email_address: nil) }

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :username, with: ->(u) { u.strip.downcase.gsub(/[\s_.]+/, "-") }

  validates :name, presence: true, length: { maximum: 100 }
  validates :email_address, presence: true, uniqueness: true,
    format: { with: URI::MailTo::EMAIL_REGEXP }, if: -> { username.blank? }
  validates :username, uniqueness: true, format: { with: /\A[a-z]+-[a-z]+-\d{4}\z/ },
    allow_nil: true
  validates :no_email_warning, acceptance: { allow_nil: false, message: "must be ticked" },
    if: :username?, on: :create
  validates :ai_provider, inclusion: { in: AgentRequest::PROVIDERS.keys }, allow_nil: true
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password, :password_confirmation, presence: true,
    on: %i[ password_reset password_change ]

  validate :validate_only_one_admin
  validate :validate_email_not_disposable, on: :create, if: :email_address?

  def email_confirmed?
    email_confirmed_at.present?
  end

  def confirm_email!
    update!(email_confirmed_at: Time.current) unless email_confirmed?
  end

  def mark_active
    touch(:last_active_at) if last_active_at.nil? || last_active_at.before?(1.day.ago)
  end

  def credits_month
    today = Date.current
    signed_up_on = created_at.to_date
    months = (today.year - signed_up_on.year) * 12 + today.month - signed_up_on.month
    months -= 1 if signed_up_on.advance(months:).after?(today)
    signed_up_on.advance(months:)...signed_up_on.advance(months: months + 1)
  end

  def monthly_agent_credits
    FREE_MONTHLY_AGENT_CREDITS
  end

  def daily_agent_credits
    FREE_DAILY_AGENT_CREDITS
  end

  def agent_on?
    ai_provider.present?
  end

  def open_agent_conversation
    latest = agent_requests.where(error: nil).last
    return unless latest&.asked? && latest.created_at.today?

    conversation = latest.conversation || latest
    conversation if conversation.follow_ups_left.positive?
  end

  def connected_at(application)
    access_tokens.where(application:, revoked_at: nil).maximum(:connected_at)
  end

  def finance_on?
    tracker_subscriptions.active.joins(:tracker).merge(Tracker.finance).exists?
  end

  private

  def anonymise_agent_requests
    agent_requests.update_all(user_id: nil, message: nil, reply: nil, transcript: nil, error: nil)
  end

  def validate_email_not_disposable
    domain = email_address.split("@").last
    disposable = DISPOSABLE_EMAIL_DOMAINS.any? do |blocked|
      domain == blocked || domain.end_with?(".#{blocked}")
    end
    errors.add(:email_address, "can't be a disposable address") if disposable
  end

  def validate_only_one_admin
    return unless is_admin? && will_save_change_to_is_admin?

    if User.where(is_admin: true).where.not(id: id).exists?
      errors.add(:base, "Can not add new admin user")
    end
  end
end
