# SEED_USER_NAME="Rahul Khandagale" SEED_USER_EMAIL=you@example.com \
#   SEED_USER_PASSWORD=your-real-password bin/rails db:seed
if (email = ENV["SEED_USER_EMAIL"]).present?
  User.find_or_create_by!(email_address: email) do |u|
    u.is_admin = true
    u.name = ENV["SEED_USER_NAME"]
    u.password = ENV.fetch("SEED_USER_PASSWORD")
    u.email_confirmed_at = Time.current
  end
  puts "user ready: #{email}"
end

load Rails.root.join("db/seeds/trackers.rb")

# Announcement
# Announcement.create!(
#   title: "New: Finance", body: %(Try the <a href="/finance">Finance page</a>.),
#   starts_at: Time.current, ends_at: 2.weeks.from_now
# )
