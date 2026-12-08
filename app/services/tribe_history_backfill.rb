# Reprise de l'activité des joueurs et des tribus à partir de l'historique du salon
# Discord des connexions/déconnexions (JOINLEAVE_CHANNEL_ID).
#
# Les messages sont relus du plus ancien au plus récent et appliqués avec leur date
# d'envoi via Player#record_activity! : le dernier message de chaque joueur l'emporte.
# Seuls les événements qui comptent pour l'état final sont appliqués (voir latest_events).
# Les sessions de jeu (en ligne / hors ligne) ne sont pas modifiées.
# À lancer une fois, de préférence worker arrêté (sinon une connexion pendant la reprise
# pourrait être écrasée par un message plus ancien).
class TribeHistoryBackfill
  PAGE_SIZE = 100 # maximum autorisé par l'API Discord
  PROGRESS_EVERY = 250

  Stats = Struct.new(:messages, :applied, :logins, :logoffs, :ignored, :players_created, :unknown_players,
                     :tribes_created, :memberships_before, :memberships_after, keyword_init: true)

  # fetch_page : lambda(before_message_id) -> tableau de messages Discord (hash JSON),
  # du plus récent au plus ancien. Injectable pour les tests.
  def initialize(since:, channel_id: nil, fetch_page: nil, logger: $stdout)
    @since = since
    @fetch_page = fetch_page || discord_fetcher(channel_id || ENV.fetch("JOINLEAVE_CHANNEL_ID"))
    @logger = logger
  end

  # dry_run : tout est appliqué dans une transaction annulée à la fin (statistiques seulement)
  def call(dry_run: false)
    messages = collect_events
    events = latest_events(messages)
    log "#{messages.size} messages de connexion/déconnexion depuis le #{@since.strftime('%d/%m/%Y %H:%M')}, " \
        "#{events.size} à appliquer"

    stats = Stats.new(messages: messages.size, applied: events.size, logins: 0, logoffs: 0,
                      ignored: messages.count { |message, _| message.eos_id.blank? }, players_created: 0,
                      unknown_players: 0, tribes_created: 0)
    ActiveRecord::Base.transaction do
      tribes_before = Tribe.count
      stats.memberships_before = TribeMembership.count

      events.each.with_index(1) do |(message, sent_at), i|
        apply(message, sent_at, stats)
        log "  … #{i}/#{events.size} appliqués" if (i % PROGRESS_EVERY).zero?
      end

      stats.tribes_created = Tribe.count - tribes_before
      stats.memberships_after = TribeMembership.count
      raise ActiveRecord::Rollback if dry_run
    end
    stats
  end

  private

  # Messages du salon postés depuis @since, du plus ancien au plus récent
  def collect_events
    events = []
    before = nil
    loop do
      page = @fetch_page.call(before)
      break if page.empty?

      page.each do |raw|
        sent_at = Time.zone.parse(raw["timestamp"])
        return events.reverse if sent_at < @since

        message = JoinLeaveMessage.parse(raw["content"])
        events << [message, sent_at] if message
      end
      before = page.last["id"]
      log "  … #{events.size} messages lus (jusqu'au #{Time.zone.parse(page.last['timestamp']).strftime('%d/%m/%Y')})"
    end
    events.reverse
  end

  # Le rejeu chronologique ne garde que le dernier état : il suffit d'appliquer, dans l'ordre,
  # la dernière connexion de chaque (joueur, map, tribu) pour les dates des tribus et les
  # appartenances, la dernière connexion de chaque joueur (création et infos du joueur) et
  # son dernier événement (dernière activité). Le résultat est identique au rejeu complet.
  def latest_events(events)
    kept = {}
    events.each_with_index do |(message, _sent_at), index|
      next if message.eos_id.blank?

      kept[[:last_event, message.eos_id]] = index
      next unless message.login?

      kept[[:last_login, message.eos_id]] = index
      tribe_id = Tribe.parse_ark_id(message.ark_tribe_id)
      kept[[:tribe, message.eos_id, message.map_name, tribe_id]] = index if tribe_id && message.map_name.present?
    end
    kept.values.uniq.sort.map { |index| events[index] }
  end

  def apply(message, sent_at, stats)
    if message.login?
      stats.logins += 1
      player = find_or_create_player(message, stats)
      player.record_activity!(message.map_name, ark_tribe_id: message.ark_tribe_id,
                                                tribe_name: message.tribe_name, at: sent_at)
    else
      stats.logoffs += 1
      player = Player.find_by(eos_id: message.eos_id)
      player ? player.update_column(:last_seen_at, sent_at) : stats.unknown_players += 1
    end
  end

  # Joueur inconnu (supprimé depuis, ou jamais enregistré) : créé à partir du message
  def find_or_create_player(message, stats)
    Player.find_by(eos_id: message.eos_id) || Player.create!(
      eos_id: message.eos_id, in_game_name: message.in_game_name, platform_name: message.platform_name,
      discord_name: message.discord_name, discord_id: message.discord_id
    ).tap { stats.players_created += 1 }
  end

  def discord_fetcher(channel_id)
    token = "Bot #{ENV.fetch('DISCORD_BOT_TOKEN')}"
    ->(before) { JSON.parse(Discordrb::API::Channel.messages(token, channel_id, PAGE_SIZE, before)) }
  end

  def log(text)
    @logger&.puts(text)
  end
end
