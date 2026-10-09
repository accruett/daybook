module DashboardHelper
  def greeting(time = Time.current)
    case time.hour
    when 0...12 then "Good morning"
    when 12...17 then "Good afternoon"
    else "Good evening"
    end
  end
end
