module Settings
  module Account
    class ExportsController < ApplicationController
      rate_limit to: 5, within: 1.hour, by: -> { Current.user.id },
        with: -> { redirect_to settings_account_path,
          alert: "You can download your data 5 times an hour. Try again later." }

      def show
        send_data JSON.pretty_generate(Accounts::Export.call(Current.user)),
          filename: "daybook-export-#{Date.current.iso8601}.json", type: :json,
          disposition: :attachment
      end
    end
  end
end
