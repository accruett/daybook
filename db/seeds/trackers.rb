# Built-in tracker catalogue. Safe to re-run: trackers are matched by key and updated in place.
# Never rename a field key or a choice option once entries exist; entries store them as is.
quality = %w[ Poor Okay Good Great ]

habits = [
  {
    key: "coding", name: "Coding", icon: "code-slash", color: "green",
    description: "Focused programming or learning-to-code time.",
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "topic", label: "Topic", type: "text" },
      { key: "focus", label: "Focus", type: "choice", options: quality }
    ]
  },
  {
    key: "communication_practice", name: "Communication practice", icon: "chat-dots",
    color: "blue",
    description: "Deliberate practice of speaking, listening, writing or presenting.",
    fields: [ { key: "duration", label: "Duration", type: "duration", required: true } ]
  },
  {
    key: "sleep", name: "Sleep", icon: "moon-stars", color: "violet",
    description: "Night sleep, logged on the day you wake up. " \
                 "Duration is derived from bed and wake times.",
    fields: [
      { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
      { key: "woke_at", label: "Woke up", type: "datetime", required: true },
      { key: "quality", label: "Sleep quality", type: "choice", options: quality }
    ]
  },
  {
    key: "workout", name: "Workout", icon: "lightning-charge", color: "orange",
    description: "Any physical exercise session.",
    fields: [
      { key: "kind", label: "Type", type: "choice", required: true,
        options: %w[ Run Walk Gym Yoga Cycling Sport Other ] },
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "intensity", label: "Intensity", type: "choice", options: %w[ Easy Moderate Hard ] }
    ]
  }
]

finance = [
  {
    key: "income", name: "Income", icon: "wallet2", color: "green",
    description: "What you receive: salary, freelance work, interest, dividends.",
    fields: [
      { key: "amount", label: "Amount", type: "money", required: true },
      { key: "source", label: "Source", type: "choice", required: true,
        options: [ "Salary", "Freelance", "Interest", "Dividend", "Gift", "Bonus",
                   "Rent received", "Refund/Cashback", "Other" ] },
      { key: "from", label: "From", type: "text" }
    ]
  },
  {
    key: "expense", name: "Expense", icon: "receipt", color: "red",
    description: "What you spend. One entry per purchase or bill.",
    fields: [
      { key: "amount", label: "Amount", type: "money", required: true },
      { key: "category", label: "Category", type: "choice", required: true,
        options: [ "Food", "Groceries", "Transport", "Rent", "Utilities", "EMI", "Insurance",
                   "Subscriptions", "Shopping", "Health", "Entertainment", "Education", "Travel",
                   "Tax", "Lent to someone", "Household help", "Personal care", "Gifts given",
                   "Other" ] },
      { key: "payment_method", label: "Paid via", type: "choice",
        options: [ "UPI", "Credit card", "Debit card", "Cash", "Net banking" ] },
      { key: "merchant", label: "Where", type: "text" }
    ]
  },
  {
    key: "investment", name: "Investment", icon: "graph-up-arrow", color: "teal",
    description: "What you put into investments or savings.",
    fields: [
      { key: "amount", label: "Amount", type: "money", required: true },
      { key: "instrument", label: "Into", type: "choice", required: true,
        options: [ "Mutual fund", "Stocks", "FD", "PPF", "NPS", "Gold", "RD", "EPF/VPF", "Bonds",
                   "Crypto", "Real estate", "Other" ] },
      { key: "goal", label: "Goal", type: "text" }
    ]
  }
]

catalogue = { "habit" => habits, "finance" => finance }
catalogue.each do |section, trackers|
  trackers.each_with_index do |attributes, index|
    tracker = Tracker.built_in.find_or_initialize_by(key: attributes[:key])
    tracker.update!(attributes.merge(section: section, position: index + 1))
  end
end
puts "trackers ready: #{catalogue.values.sum(&:size)}" unless Rails.env.test?
