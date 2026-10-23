module Agents
  class AskUserTool < RubyLLM::Tool
    description "Asks the user for required values their message didn't give. They answer in " \
      "their next message."
    parameters(
      type: "object",
      properties: {
        question: { type: "string", description: "One short question naming every missing value" }
      },
      required: %w[ question ]
    )

    attr_reader :question

    def initialize(last_turn: false)
      @last_turn = last_turn
    end

    def name
      "ask_user"
    end

    def execute(question:)
      if @last_turn
        return { error: "This chat can't take another answer. Log what you can and tell the " \
          "user what's still missing, so they can send it in a new message." }
      end

      @question = question
      "The user will answer in their next message. End your reply with this question."
    end
  end
end
