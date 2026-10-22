Rails.application.config.after_initialize do
  Rails.error.subscribe(Errors::Subscriber.new) if Rails.env.production?
end
