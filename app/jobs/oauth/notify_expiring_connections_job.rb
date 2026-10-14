module Oauth
  class NotifyExpiringConnectionsJob < ApplicationJob
    def perform
      NotifyExpiringConnections.call
    end
  end
end
