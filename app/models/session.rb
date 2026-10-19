# == Schema Information
#
# Table name: sessions
# Database name: primary
#
#  id         :bigint           not null, primary key
#  ip_address :string
#  user_agent :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_sessions_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class Session < ApplicationRecord
  belongs_to :user

  scope :unused, -> { where(updated_at: ...30.days.ago) }

  def mark_used
    touch if updated_at.before?(1.day.ago)
    user.mark_active
  end

  def device_name
    parsed = UserAgent.parse(user_agent.to_s)

    if parsed.platform
      "#{parsed.browser} on #{parsed.platform}"
    else
      "Unknown browser"
    end
  end
end
