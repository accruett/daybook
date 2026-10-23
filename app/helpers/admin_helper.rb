module AdminHelper
  def admin_account(user)
    if user
      user.email_address || user.username
    else
      "Deleted account"
    end
  end

  def admin_cost(cost)
    if cost
      number_to_currency(cost, unit: "$", precision: 5)
    else
      "—"
    end
  end
end
