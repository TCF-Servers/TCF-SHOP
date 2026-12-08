# Appartenance d'un joueur à une tribu (une seule tribu par joueur et par map)
class TribeMembership < ApplicationRecord
  belongs_to :player
  belongs_to :tribe
  # Unicité (player_id, tribe_id) garantie par l'index unique, sur lequel s'appuie create_or_find_by!
end
