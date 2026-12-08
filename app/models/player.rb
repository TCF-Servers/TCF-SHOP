class Player < ApplicationRecord
  has_one :game_session, dependent: :destroy
  has_one :user, dependent: :nullify
  has_many :votes, dependent: :destroy
  has_many :valid_votes, -> { where(vote_valid: true) }, class_name: 'Vote'
  has_many :rcon_executions, dependent: :nullify
  has_many :monthly_rewards, dependent: :nullify
  has_many :tribe_memberships, dependent: :delete_all
  has_many :tribes, through: :tribe_memberships

  validates :eos_id, uniqueness: true, allow_blank: true
  
  # Configuration de pg_search
  include PgSearch::Model
  pg_search_scope :search_by_name,
                  against: :in_game_name,
                  using: {
                    tsearch: { prefix: true, any_word: true },
                    trigram: { threshold: 0.3 }
                  }

  pg_search_scope :search_by_query,
                  against: { in_game_name: 'A', eos_id: 'C' },
                  associated_against: { tribes: { name: 'B' } },
                  using: {
                    tsearch: { prefix: true, any_word: true },
                    trigram: { threshold: 0.2 }
                  }
  
  # Méthodes pour la gestion des sessions
  def online?
    game_session&.online? || false
  end
  
  def current_map
    game_session&.map_name
  end
  
  # Connexion sur une map. Met à jour la dernière activité du joueur et, si le serveur
  # envoie un ID de tribu valide, la tribu (nom, dernière activité) et son appartenance.
  # Un ID 0 (pas de perso sur cette map, ex. reconnexion sur la mauvaise map) ne touche
  # à aucune tribu : les appartenances existantes sont conservées.
  def connect!(map_name, ark_tribe_id: nil, tribe_name: nil)
    now = Time.current

    transaction do
      self.votes_count = valid_votes.count if votes_count.nil?

      if game_session.nil?
        create_game_session!(map_name: map_name, online: true)
      else
        game_session.connect!(map_name)
      end

      record_activity!(map_name, ark_tribe_id: ark_tribe_id, tribe_name: tribe_name, at: now)
    end
  end

  # Enregistre une activité du joueur à l'instant `at`, sans toucher à sa session :
  # dernière activité sur le cluster et, si l'ID de tribu est valide, tribu et appartenance
  # sur cette map. Aussi utilisé par la reprise de l'historique Discord (rejouée dans l'ordre).
  def record_activity!(map_name, ark_tribe_id: nil, tribe_name: nil, at: Time.current)
    update!(last_seen_at: at)
    record_tribe!(map_name, ark_tribe_id, tribe_name, at)
  end

  def disconnect!
    update_column(:last_seen_at, Time.current) if persisted?
    game_session&.disconnect!
  end

  # Tribu du joueur sur une map donnée
  def tribe_on(map_name)
    tribes.find_by(map_name: map_name)
  end

  # Noms des tribus du joueur (toutes maps), pour l'affichage
  def tribe_names
    tribes.map(&:name).compact_blank.uniq.sort.join(", ")
  end

  # Méthode pour vérifier si le joueur peut voter
  # Ne compte que les votes valides et ajoute une marge de 5 minutes
  def can_vote?(hours = 2, max_votes = 3)
    recent = valid_votes.recent(hours).order(created_at: :asc).load
    return true if recent.size < max_votes

    # Si on a 3 votes valides, vérifier que le plus ancien a plus de 2h + 5min
    recent.first.created_at < (hours.hours + 5.minutes).ago
  end
  
  # Méthode pour obtenir le nombre de votes valides récents
  def recent_votes_count(hours = 2)
    valid_votes.recent(hours).count
  end

  def update_votes_count!
    increment!(:votes_count)
  end

  def current_month_valid_votes
    valid_votes.where(created_at: Time.current.all_month).count
  end

  def last_month_valid_votes
    last_month = Time.current.last_month
    valid_votes.where(created_at: last_month.all_month).count
  end
  
  # Méthode de classe pour rechercher un joueur de manière flexible
  def self.find_by_flexible_name(name)
    # Essayer une correspondance exacte d'abord
    player = find_by(in_game_name: name)
    return player if player
    
    # Essayer une correspondance insensible à la casse
    player = where("LOWER(in_game_name) = LOWER(?)", name).first
    return player if player
    
    # Utiliser pg_search pour une recherche plus flexible
    first_word = name.split(/\s+|[^a-zA-Z0-9]/).first
    return nil if first_word.blank?
    
    search_by_name(first_word).first
  end

  private

  def record_tribe!(map_name, ark_tribe_id, tribe_name, seen_at)
    ark_id = Tribe.parse_ark_id(ark_tribe_id)
    return if map_name.blank? || ark_id.nil?

    tribe = Tribe.create_or_find_by!(map_name: map_name, ark_tribe_id: ark_id)
    tribe.name = tribe_name if tribe_name.present? # le nom suit les renommages en jeu
    tribe.update!(last_seen_at: seen_at)

    # Un joueur n'a qu'une tribu par map : il a quitté ses anciennes tribus sur cette map
    tribe_memberships.where(tribe_id: Tribe.where(map_name: map_name).where.not(id: tribe.id)).delete_all

    membership = tribe_memberships.create_or_find_by!(tribe: tribe)
    membership.update!(last_seen_at: seen_at)
    tribes.reset
  end
end
