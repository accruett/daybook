module FinanceHelper
  TABS = { "income" => "Income", "expense" => "Expenses", "investment" => "Investments" }.freeze
  INDIAN_GROUPING = /(\d+?)(?=(\d\d)+(\d)(?!\d))/

  def rupees(amount)
    precision = amount.to_d.frac.zero? ? 0 : 2
    number_to_currency(amount, unit: "₹", precision:, delimiter_pattern: INDIAN_GROUPING)
  end

  def plain_amount(amount)
    number_with_precision(amount, precision: 2, strip_insignificant_zeros: true)
  end

  def budget_used(spent, budget)
    (100 * spent / budget).round
  end

  def budget_bar_width(spent, budget)
    [ 100 * spent / budget, 100 ].min.round(1)
  end

  def finance_entry_details(entry)
    entry.tracker.fields.filter_map do |field|
      entry_value(field, entry.data[field["key"]]) unless field["key"] == "amount"
    end
  end

  def finance_entry_date(month)
    month[:current] ? Date.current : month[:date].end_of_month
  end

  def finance_month_path(date, tab)
    finance_path(month: date.strftime("%Y-%m"), tab: (tab unless tab == "expense"))
  end
end
