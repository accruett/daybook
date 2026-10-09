module Finance
  class ActivationsController < ApplicationController
    def create
      Finance::Enable.call(user: Current.user)
      redirect_to finance_path, notice: "Finance is on. Income, Expense and Investment are ready."
    end

    def destroy
      Finance::Disable.call(user: Current.user)
      redirect_to finance_path, notice: "Finance is off. Your entries are kept."
    end
  end
end
