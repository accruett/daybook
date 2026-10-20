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

    def name
      "ask_user"
    end

    def execute(question:)
      @question = question
      "The user will answer in their next message. End your reply with this question."
    end
  end
end
