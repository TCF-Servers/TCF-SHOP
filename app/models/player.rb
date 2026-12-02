class Player < ApplicationRecord
  has_one :game_session, dependent: :destroy
  has_one :user, dependent: :nullify
  has_many :votes, dependent: :destroy
  has_many :valid_votes, -> { where(vote_valid: true) }, class_name: 'Vote'
  has_many :rcon_executions, dependent: :nullify
  has_many :monthly_rewards, dependent: :nullify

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
                  against: { in_game_name: 'A', tribe_name: 'B', eos_id: 'C' },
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
  
  def connect!(map_name)
    # Créer ou mettre à jour la session
    self.update(votes_count: self.valid_votes.count) if self.votes_count.nil?
    
    if game_session.nil?
      create_game_session(map_name: map_name, online: true)
    else
      game_session.connect!(map_name)
    end
  end
  
  def disconnect!
    game_session&.disconnect!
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
end
