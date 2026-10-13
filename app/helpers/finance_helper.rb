module FinanceHelper
  TABS = { "income" => "Income", "expense" => "Expenses", "investment" => "Investments" }.freeze
  INDIAN_GROUPING = /(\d+?)(?=(\d\d)+(\d)(?!\d))/

  def rupees(amount)
    precision = amount.to_d.frac.zero? ? 0 : 2
    number_to_currency(amount, unit: "₹", precision:, delimiter_pattern: INDIAN_GROUPING)
  end

  def finance_entry_details(entry)
    entry.tracker.fields.filter_map do |field|
      entry.data[field["key"]].presence unless field["key"] == "amount"
    end
  end

  def finance_entry_date(month)
    month[:current] ? Date.current : month[:date].end_of_month
  end

  def finance_month_path(date, tab)
    finance_path(month: date.strftime("%Y-%m"), tab: (tab unless tab == "income"))
  end
end
