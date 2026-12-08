# Durée écoulée depuis un instant, formatée en français court : "5min", "2h 07min", "3 j", "2 mois", "1 an"
module ElapsedTime
  module_function

  def since(time)
    return nil unless time

    seconds = (Time.current - time).to_i
    minutes = seconds / 60
    hours = minutes / 60
    days = hours / 24

    if days >= 365
      "#{days / 365} an#{'s' if days >= 730}"
    elsif days >= 30
      "#{days / 30} mois"
    elsif days.positive?
      "#{days} j"
    elsif hours.positive?
      "#{hours}h #{(minutes % 60).to_s.rjust(2, '0')}min"
    else
      "#{minutes}min"
    end
  end
end
