class FinanceController < ApplicationController
  before_action :require_finance, only: %i[ budget update_budget ]

  def show
    return render :off unless Current.user.finance_on?

    @month = Finance::Month.call(user: Current.user, month: month_param || Date.current)
    budget = Finance::CopyBudget.call(user: Current.user, month: @month[:date])
    @budget = Finance::BudgetStatus.call(budget:, month: @month)
    @tab = FinanceHelper::TABS.key?(params[:tab]) ? params[:tab] : "expense"
    @trackers = Tracker.built_in.finance.ordered.to_a
    @tracker = @trackers.find { |tracker| tracker.key == @tab }
  end

  def budget
    @budget = Finance::CopyBudget.call(user: Current.user, month: budget_month) ||
      Current.user.budgets.new(month: budget_month)
  end

  def update_budget
    budget_params = params.expect(budget: [ :amount, categories: Budget::CATEGORIES ])
    @budget = Finance::SetBudget.call(user: Current.user, month: budget_month,
      amount: budget_params[:amount], categories: budget_params[:categories])

    if @budget.errors.none?
      refresh_page notice: "Budget saved."
    else
      render :budget, status: :unprocessable_content
    end
  end

  private
    def require_finance
      head :not_found unless Current.user.finance_on?
    end

    def month_param
      Date.strptime(params[:month], "%Y-%m") if params[:month].is_a?(String)
    rescue Date::Error
      nil
    end

    def budget_month
      [ month_param || Date.current, Date.current ].min.beginning_of_month
    end
end
