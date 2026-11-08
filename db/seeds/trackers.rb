# Built-in tracker catalogue. Safe to re-run: trackers are matched by key and updated in place.
# Never rename a field key or a choice option once entries exist; entries store them as is.
quality = %w[ Poor Okay Good Great ]

habits = [
  {
    key: "deep_work", name: "Deep work", icon: "laptop", color: "green",
    description: "Focused, distraction-free time on your most important work or study.",
    suggestion: "Did 2 hours of deep work",
    reminders: [ { hour: 21, text: "How much deep work did you do today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "task", label: "What on", type: "text" },
      { key: "focus", label: "Focus", type: "choice", options: quality }
    ]
  },
  {
    key: "learning", name: "Learning", icon: "mortarboard", color: "blue",
    description: "Time spent learning a skill or subject.",
    suggestion: "Learnt Spanish for 30 min",
    reminders: [ { hour: 21, text: "Did you learn anything today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "topic", label: "Topic", type: "text" },
      { key: "method", label: "How", type: "choice",
        options: %w[ Course Video Podcast Practice Other ] }
    ]
  },
  {
    key: "reading", name: "Reading", icon: "book", color: "teal",
    description: "Reading books or long-form articles.",
    suggestion: "Read for 20 minutes",
    reminders: [ { hour: 21, text: "Did you read today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "title", label: "Title", type: "text" },
      { key: "format", label: "Format", type: "choice",
        options: %w[ Book E-book Audiobook Articles ] }
    ]
  },
  {
    key: "screen_time", name: "Screen time", icon: "phone", color: "red",
    description: "Total phone screen time for the day, from your phone's screen-time report.",
    suggestion: "4h 30m screen time today",
    reminders: [ { hour: 21, text: "What does your screen time say for today?" } ],
    fields: [
      { key: "duration", label: "Total", type: "duration", required: true },
      { key: "top_app", label: "Top app", type: "text" }
    ]
  },
  {
    key: "offline_time", name: "Offline time", icon: "tree", color: "green",
    description: "Time spent away from screens.",
    suggestion: "Went for a walk without my phone for an hour",
    reminders: [ { hour: 21, text: "How long were you away from screens today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "activity", label: "Doing", type: "choice",
        options: [ "Outdoors", "Family & friends", "Hobby", "Chores", "Other" ] }
    ]
  },
  {
    key: "mindfulness", name: "Mindfulness", icon: "flower1", color: "violet",
    description: "Meditation, breathing exercises or journaling.",
    suggestion: "Meditated for 10 minutes",
    reminders: [ { hour: 21, text: "Did you take a mindful moment today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "practice", label: "Practice", type: "choice",
        options: %w[ Meditation Breathing Journaling Other ] }
    ]
  },
  {
    key: "sleep", name: "Sleep", icon: "moon-stars", color: "violet",
    description: "Night sleep, logged on the day you wake up. " \
                 "Duration is derived from bed and wake times.",
    suggestion: "Slept from 11 pm to 6:30 am",
    reminders: [ { hour: 9, text: "How did you sleep last night?" } ],
    fields: [
      { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
      { key: "woke_at", label: "Woke up", type: "datetime", required: true },
      { key: "quality", label: "Sleep quality", type: "choice", options: quality }
    ]
  },
  {
    key: "workout", name: "Workout", icon: "lightning-charge", color: "orange",
    description: "Any physical exercise session.",
    suggestion: "45 min at the gym",
    reminders: [ { hour: 21, text: "Did you work out today?" } ],
    fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "kind", label: "Type", type: "choice",
        options: %w[ Run Walk Gym Yoga Cycling Sport Other ] },
      { key: "intensity", label: "Intensity", type: "choice", options: %w[ Easy Moderate Hard ] }
    ]
  },
  {
    key: "meals", name: "Meals", icon: "egg-fried", color: "orange",
    description: "What you ate, one entry per meal or one for the whole day. " \
                 "An AI can estimate protein and calories from what you ate.",
    suggestion: "Had 3 eggs and 2 rotis for lunch",
    reminders: [
      { hour: 9, text: "What did you have for breakfast?", logged_with: { meal: "Breakfast" } },
      { hour: 15, text: "What did you have for lunch?", logged_with: { meal: "Lunch" } },
      { hour: 21, text: "What did you have for dinner?", logged_with: { meal: "Dinner" } }
    ],
    fields: [
      { key: "food", label: "What you ate", type: "text", required: true },
      { key: "meal", label: "Meal", type: "choice", options: %w[ Breakfast Lunch Dinner Snack ] },
      { key: "protein", label: "Protein (g)", type: "number" },
      { key: "calories", label: "Calories", type: "number" }
    ]
  }
]

finance = [
  {
    key: "income", name: "Income", icon: "wallet2", color: "green",
    description: "What you receive: salary, freelance work, interest, dividends.",
    suggestion: "Got my ₹50,000 salary",
    reminders: [ { hour: 21, wday: 1, text: "Did any income come in this past week?" } ],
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
    description: "What you spend, one entry per purchase or bill. What is the thing you " \
                 "bought, Where is the shop or app.",
    suggestion: "Spent ₹450 on lunch",
    reminders: [ { hour: 21, text: "What did you spend today?" } ],
    fields: [
      { key: "amount", label: "Amount", type: "money", required: true },
      { key: "category", label: "Category", type: "choice", required: true,
        options: Budget::CATEGORIES },
      { key: "payment_method", label: "Paid via", type: "choice",
        options: [ "UPI", "Credit card", "Debit card", "Cash", "Net banking" ] },
      { key: "item", label: "What", type: "text" },
      { key: "merchant", label: "Where", type: "text" }
    ]
  },
  {
    key: "investment", name: "Investment", icon: "graph-up-arrow", color: "teal",
    description: "What you put into investments or savings.",
    suggestion: "Put ₹5,000 in a mutual fund",
    reminders: [ { hour: 21, text: "Did you invest or save anything today?" } ],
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
