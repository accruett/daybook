module Users
  class GenerateUsername
    WORDS = YAML.load_file(Rails.root.join("config/usernames.yml"))

    def self.call
      loop do
        username = [
          WORDS["adjectives"].sample(random: SecureRandom),
          WORDS["nouns"].sample(random: SecureRandom),
          format("%04d", SecureRandom.random_number(10_000))
        ].join("-")
        return username unless User.exists?(username:)
      end
    end
  end
end
