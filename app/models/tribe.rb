# Tribu ARK sur une map donnée. Une même équipe de joueurs peut avoir une tribu
# différente (ID et nom) sur chaque map : l'identité est (map_name, ark_tribe_id).
class Tribe < ApplicationRecord
  include MapNaming

  # Inactivité au-delà de laquelle une tribu est proposée au nettoyage
  INACTIVITY_PERIOD = 1.month

  has_many :tribe_memberships, dependent: :delete_all
  has_many :players, through: :tribe_memberships

  validates :map_name, presence: true
  # Unicité (map_name, ark_tribe_id) garantie par l'index unique, sur lequel s'appuie create_or_find_by!
  validates :ark_tribe_id, presence: true, numericality: { only_integer: true, greater_than: 0 }

  # Tribus à nettoyer : personne ne s'est connecté sur cette map depuis `since`, et aucun
  # de leurs membres ne s'est connecté sur l'ensemble du cluster depuis `since`
  # (une équipe qui ne joue plus que sur une autre map n'est donc pas signalée).
  scope :inactive_on_cluster, lambda { |since = INACTIVITY_PERIOD.ago|
    active_tribe_ids = TribeMembership.joins(:player).where(players: { last_seen_at: since.. }).select(:tribe_id)

    where(last_seen_at: ...since).or(where(last_seen_at: nil)).where.not(id: active_tribe_ids)
  }

  # ID de tribu envoyé par le serveur, ou nil s'il ne désigne pas une vraie tribu :
  # vide, non numérique, ou 0 (joueur sans tribu, ou sans personnage sur cette map,
  # par exemple quand il se connecte sur la mauvaise map).
  def self.parse_ark_id(value)
    id = Integer(value.to_s.strip, 10, exception: false)
    id if id&.positive? && id < 2**63
  end

  # Dernière connexion d'un membre sur l'ensemble du cluster
  def last_member_seen_at
    players.filter_map(&:last_seen_at).max
  end
end
