require "rails_helper"
require "fugit"

RSpec.describe "config/recurring.yml" do
  tasks = Rails.application.config_for(:recurring, env: "production")

  tasks.each do |name, task|
    describe name.to_s do
      it "has a schedule Solid Queue can parse" do
        expect(Fugit.parse(task[:schedule])).to be_a(Fugit::Cron)
      end

      it "calls a method that exists" do
        receiver, method = task[:command].match(/\A([\w:]+)\.(\w+)/).captures

        expect(receiver.constantize).to respond_to(method)
      end
    end
  end
end
