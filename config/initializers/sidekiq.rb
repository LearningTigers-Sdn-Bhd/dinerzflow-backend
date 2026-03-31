# frozen_string_literal: true

# Only configure Sidekiq if the adapter is set to sidekiq
# This allows development/test to run without Redis if using good_job
if Rails.application.config.active_job.queue_adapter == :sidekiq
  Sidekiq.configure_server do |config|
    config.redis = { url: ENV.fetch("REDIS_URL", "redis://localhost:6379/1") }
  end

  Sidekiq.configure_client do |config|
    config.redis = { url: ENV.fetch("REDIS_URL", "redis://localhost:6379/1") }
  end
end
