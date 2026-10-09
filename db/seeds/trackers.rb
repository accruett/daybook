# Built-in tracker catalogue. Safe to re-run: trackers are matched by key and updated in place.
# Never rename a field key once entries exist; entries store their values under it.
quality = %w[ Poor Okay Good Great ]

catalogue = [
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

catalogue.each_with_index do |attributes, index|
  tracker = Tracker.built_in.find_or_initialize_by(key: attributes[:key])
  tracker.update!(attributes.merge(section: "habit", position: index + 1))
end
puts "trackers ready: #{catalogue.size}" unless Rails.env.test?
