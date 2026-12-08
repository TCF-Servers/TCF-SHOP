# Distribution des récompenses mensuelles aux meilleurs votants.
#
# Classement "dense" : avec 50, 40, 40, 30 votes les rangs sont 1, 2, 2, 3.
# Les ex-aequo partagent le même rang, donc la même récompense, et on récompense
# les MonthlyRewardTier::MAX_RANK premiers *rangs* (potentiellement plus de 10 joueurs).
class MonthlyRewardDistributor
  class Error < StandardError; end

  MONTH_NAMES = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

  Entry = Struct.new(:player, :rank, :vote_count, :points, keyword_init: true)

  class << self
    # Joueurs classés du mois (rang <= MAX_RANK), avec les attributs virtuels
    # `vote_count` et `reward_rank`. Exclut les joueurs sans EOS ID (AddPoints impossible)
    # et ceux sous le coup d'un ban actif.
    def ranking(month)
      counts = Player.joins(:valid_votes)
                     .where(votes: { created_at: month.to_date.in_time_zone.all_month })
                     .where.not(eos_id: [nil, ""])
                     .where("LOWER(players.eos_id) NOT IN (?)", BannedPlayer.active.select(:eos_id))
                     .group("players.id")
                     .select("players.*, COUNT(votes.id) AS vote_count, " \
                             "DENSE_RANK() OVER (ORDER BY COUNT(votes.id) DESC) AS reward_rank")

      Player.from(counts, :players)
            .where("players.reward_rank <= ?", MonthlyRewardTier::MAX_RANK)
            .order("players.reward_rank ASC, players.in_game_name ASC")
            .includes(:game_session, :tribes)
    end

    # Classement du mois croisé avec le barème : seuls les rangs dotés d'un palier sont gardés.
    def preview(month)
      points_by_rank = MonthlyRewardTier.points_by_rank
      ranking(month).filter_map do |player|
        points = points_by_rank[player.reward_rank]
        next unless points

        Entry.new(player: player, rank: player.reward_rank, vote_count: player.vote_count, points: points)
      end
    end

    # Crée la distribution du mois puis envoie les points via RCON.
    # Lève MonthlyRewardDistributor::Error si la distribution est impossible.
    def distribute!(month:, user:)
      month = month.to_date.beginning_of_month
      raise Error, "Le barème des récompenses est vide." unless MonthlyRewardTier.exists?
      raise Error, "Les récompenses de #{month_label(month)} ont déjà été distribuées." if distributed?(month)

      entries = preview(month)
      raise Error, "Aucun joueur à récompenser pour #{month_label(month)}." if entries.empty?

      distribution = create_distribution!(month, user, entries)
      distribution.monthly_rewards.each { |reward| deliver(reward, user) }
      distribution
    end

    # Relance l'envoi des récompenses en échec (ou restées en attente).
    def retry_failed!(distribution, user)
      distribution.monthly_rewards.where(status: %i[failed pending]).each { |reward| deliver(reward, user) }
      distribution
    end

    # "novembre 2026"
    def month_label(month)
      "#{MONTH_NAMES[month.month - 1]} #{month.year}"
    end

    def distributed?(month)
      MonthlyRewardDistribution.exists?(month: month.to_date.beginning_of_month)
    end

    # Envoie AddPoints sur la map courante du joueur (sinon map par défaut), comme le bot pour les votes,
    # et journalise un RconExecution. Met à jour le statut de la récompense.
    def deliver(reward, user)
      execution = RconDispatcher.execute_and_log(
        reward.rcon_command,
        map_name: reward.player&.current_map,
        user: user,
        player: reward.player
      )

      if execution.success?
        reward.update!(status: :sent, sent_at: Time.current, rcon_response: execution.response)
      else
        reward.update!(status: :failed, rcon_response: execution.response)
      end
      reward
    end

    private

    def create_distribution!(month, user, entries)
      MonthlyRewardDistribution.transaction do
        distribution = MonthlyRewardDistribution.create!(month: month, distributed_by: user)
        entries.each do |entry|
          distribution.monthly_rewards.create!(
            player: entry.player,
            eos_id: entry.player.eos_id,
            in_game_name: entry.player.in_game_name,
            rank: entry.rank,
            votes_count: entry.vote_count,
            points: entry.points
          )
        end
        distribution
      end
    rescue ActiveRecord::RecordNotUnique
      raise Error, "Les récompenses de #{month_label(month)} ont déjà été distribuées."
    rescue ActiveRecord::RecordInvalid => e
      raise Error, e.record.errors.full_messages.to_sentence
    end
  end
end
