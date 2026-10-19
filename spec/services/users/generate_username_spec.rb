require "rails_helper"

RSpec.describe Users::GenerateUsername, type: :service do
  it "returns an adjective, a noun and four digits that make a valid username" do
    username = described_class.call

    expect(username).to match(/\A[a-z]+-[a-z]+-\d{4}\z/)
    expect(build(:user, :no_email, username:)).to be_valid
  end

  it "tries again when the username is taken" do
    stub_const("#{described_class}::WORDS", { "adjectives" => [ "calm" ], "nouns" => [ "otter" ] })
    allow(SecureRandom).to receive(:random_number).with(10_000).and_return(4821, 7)
    create(:user, :no_email, username: "calm-otter-4821")

    expect(described_class.call).to eq("calm-otter-0007")
  end

  describe "word lists" do
    let(:adjectives) { described_class::WORDS["adjectives"] }
    let(:nouns) { described_class::WORDS["nouns"] }

    it "holds hundreds of short lowercase words in each list" do
      [ adjectives, nouns ].each do |words|
        expect(words.size).to be >= 600
        expect(words).to all(match(/\A[a-z]{1,8}\z/))
        expect(words.uniq).to eq(words)
      end
    end

    it "keeps the two lists apart" do
      expect(adjectives & nouns).to be_empty
    end

    it "leaves out words that could read as rude or hurtful" do
      blocked = %w[
        ass bitch booby cock shag tit pig rat ape monkey gorilla beaver cougar frog toad worm
        hot sexy naughty dirty gay queer wet hard stiff big fat thick easy loose naked kinky
        black white brown yellow red dark pale fair dusky native exotic tribal savage
      ]

      expect((adjectives + nouns) & blocked).to be_empty
    end
  end
end
