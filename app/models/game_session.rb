class GameSession < ApplicationRecord
  include MapNaming

  belongs_to :player

  # Scopes
  scope :online, -> { where(online: true) }
  scope :on_map, ->(map_name) { where(map_name: map_name) }

  # Méthodes
  def connect!(map_name)
    update(online: true, map_name: map_name)
  end

  def disconnect!
    update(online: false)
  end

  # Durée de connexion formatée
  def online_duration
    return nil unless online?

    seconds = (Time.current - updated_at).to_i
    hours = seconds / 3600
    minutes = (seconds % 3600) / 60

    if hours > 0
      "#{hours}h #{minutes.to_s.rjust(2, '0')}min"
    else
      "#{minutes}min"
    end
  end

  # Temps écoulé depuis la dernière déconnexion (updated_at = moment du passage hors ligne)
  def offline_duration
    return nil if online?

    ElapsedTime.since(updated_at)
  end
end
