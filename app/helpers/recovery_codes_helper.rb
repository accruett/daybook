module RecoveryCodesHelper
  def recovery_codes_text(username, codes)
    [
      "Daybook recovery codes",
      "Username: #{username}",
      "",
      *codes,
      "",
      "Each code works once, to reset your password if you forget it."
    ].join("\n")
  end
end
