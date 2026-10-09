class FinanceController < ApplicationController
  def show
    return render :off unless Current.user.finance_on?

    @month = Finance::Month.call(user: Current.user, month: month_param || Date.current)
    @tab = FinanceHelper::TABS.key?(params[:tab]) ? params[:tab] : "income"
  end

  private
    def month_param
      Date.strptime(params[:month], "%Y-%m") if params[:month].is_a?(String)
    rescue Date::Error
      nil
    end
end
