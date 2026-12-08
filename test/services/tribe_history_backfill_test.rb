require "test_helper"
require "minitest/mock"

class TribeHistoryBackfillTest < ActiveSupport::TestCase
  EOS = "0002aabbccddeeff00112233445566ff".freeze

  setup do
    @next_id = 1000
  end

  test "rejoue les connexions dans l'ordre chronologique et s'arrête à la date de début" do
    messages = [
      login("TheCenter_WP", 3, "Truc", 1.day.ago),
      logoff(2.days.ago),
      login("TheIsland_WP", 2, "Bidule", 3.weeks.ago),
      login("TheIsland_WP", 99, "Trop vieille", 3.months.ago) # avant la date de début
    ]

    stats = run_backfill(messages, since: 2.months.ago)

    player = Player.find_by!(eos_id: EOS)
    assert_equal %w[Bidule Truc], player.tribes.map(&:name).sort
    assert_in_delta 3.weeks.ago, Tribe.find_by!(name: "Bidule").last_seen_at, 1
    assert_in_delta 1.day.ago, player.last_seen_at, 1
    assert_not Tribe.exists?(ark_tribe_id: 99)
    assert_equal 3, stats.messages
    assert_equal 2, stats.logins
    # La déconnexion est suivie d'une connexion plus récente : inutile de la rejouer
    assert_equal 0, stats.logoffs
    assert_equal 1, stats.players_created
    assert_equal 2, stats.tribes_created
  end

  test "parcourt toutes les pages de l'historique" do
    messages = (1..5).map { |i| login("TheIsland_WP", i, "Tribu #{i}", i.days.ago) }
    pages = messages.each_slice(2).to_a
    requested = []
    fetch = lambda do |before|
      requested << before
      pages.shift || []
    end

    TribeHistoryBackfill.new(since: 2.months.ago, fetch_page: fetch, logger: nil).call

    assert_equal 5, Tribe.count
    # Le joueur a changé de tribu sur la map : seule la plus récente (1 jour) est gardée
    assert_equal ["Tribu 1"], Player.find_by!(eos_id: EOS).tribes.map(&:name)
    assert_equal [nil, messages[1]["id"], messages[3]["id"], messages[4]["id"]], requested
  end

  test "une connexion avec un TribeId à 0 ne touche pas aux tribus" do
    run_backfill([login("LostColony_WP", 0, "", 1.day.ago), login("TheIsland_WP", 2, "Bidule", 3.weeks.ago)],
                 since: 2.months.ago)

    assert_equal ["Bidule"], Player.find_by!(eos_id: EOS).tribes.map(&:name)
  end

  test "ne modifie pas la session de jeu des joueurs existants" do
    player = Player.create!(eos_id: EOS, in_game_name: "Wulfens")
    player.create_game_session!(online: false, map_name: "Ragnarok_WP")

    run_backfill([login("TheIsland_WP", 2, "Bidule", 1.day.ago)], since: 2.months.ago)

    assert_equal "Ragnarok_WP", player.reload.current_map
    assert_not player.online?
  end

  test "rejouer deux fois donne le même résultat" do
    messages = [login("TheIsland_WP", 2, "Bidule", 3.weeks.ago), login("TheCenter_WP", 3, "Truc", 1.day.ago)]

    run_backfill(messages, since: 2.months.ago)
    snapshot = [Tribe.pluck(:name, :last_seen_at).sort, TribeMembership.count]
    run_backfill(messages, since: 2.months.ago)

    assert_equal snapshot, [Tribe.pluck(:name, :last_seen_at).sort, TribeMembership.count]
  end

  test "dry_run n'enregistre rien mais renvoie les statistiques" do
    stats = run_backfill([login("TheIsland_WP", 2, "Bidule", 1.day.ago)], since: 2.months.ago, dry_run: true)

    assert_equal 1, stats.tribes_created
    assert_equal 0, Tribe.count
    assert_equal 0, Player.count
  end

  test "n'applique que les événements utiles, avec le même résultat que le rejeu complet" do
    other = "0003aabbccddeeff00112233445566ff"
    messages = [
      login("TheIsland_WP", 2, "Bidule", 40.days.ago),
      login("TheIsland_WP", 2, "Bidule", 30.days.ago),
      logoff(30.days.ago + 1.hour),
      login("TheCenter_WP", 3, "Truc", 25.days.ago),
      login("TheIsland_WP", 5, "Nouvelle", 20.days.ago), # change de tribu sur The Island
      login("TheIsland_WP", 2, "Bidule renommée", 15.days.ago, eos: other),
      login("LostColony_WP", 0, "", 10.days.ago), # mauvaise map
      login("TheCenter_WP", 3, "Truc", 5.days.ago),
      login("TheCenter_WP", 3, "Truc", 4.days.ago, eos: other),
      logoff(4.days.ago + 2.hours),
      { "id" => "1", "timestamp" => 3.days.ago.iso8601(3), "content" => "**TheIsland_WP:** Player logged in" }
    ].sort_by { |m| m["timestamp"] }.reverse
    @messages = messages

    # Rejeu complet de référence : tous les messages avec un EOS ID, sans filtrage
    all_events = ->(events) { events.reject { |message, _| message.eos_id.blank? } }
    full = snapshot_after { |backfill| backfill.stub(:latest_events, all_events) { backfill.call } }
    filtered_stats = nil
    filtered = snapshot_after { |backfill| filtered_stats = backfill.call }

    assert_equal full, filtered
    assert_equal 11, filtered_stats.messages
    assert_equal 1, filtered_stats.ignored
    assert_operator filtered_stats.applied, :<, 10
  end

  private

  # Joue la reprise sur `@messages` à partir d'une base vide et renvoie l'état obtenu
  def snapshot_after(&)
    [TribeMembership, Tribe, GameSession, Player].each(&:delete_all)
    pages = [@messages]
    backfill = TribeHistoryBackfill.new(since: 2.months.ago, fetch_page: ->(_) { pages.shift || [] }, logger: nil)
    yield backfill
    {
      players: Player.order(:eos_id).pluck(:eos_id, :last_seen_at, :in_game_name),
      tribes: Tribe.order(:map_name, :ark_tribe_id).pluck(:map_name, :ark_tribe_id, :name, :last_seen_at),
      memberships: TribeMembership.joins(:player, :tribe).order("players.eos_id", "tribes.map_name")
                                  .pluck("players.eos_id", "tribes.map_name", "tribes.ark_tribe_id", :last_seen_at)
    }
  end

  def run_backfill(messages, since:, dry_run: false)
    pages = [messages]
    fetch = ->(_before) { pages.shift || [] }
    TribeHistoryBackfill.new(since: since, fetch_page: fetch, logger: nil).call(dry_run: dry_run)
  end

  def login(map_name, tribe_id, tribe_name, at, eos: EOS)
    raw(at, <<~MSG)
      **#{map_name.delete_suffix('_WP')}_WP:** Player logged in
      **PlatformName:** `Steam`
      **IngameName**: `Wulfens`
      **EOS:** `#{eos}`
      **TribeId:** `#{tribe_id}`
      **TribeName:** `#{tribe_name}`
    MSG
  end

  def logoff(at)
    raw(at, "**TheCenter_WP:** Player logged off\n**IngameName**: `Wulfens`\n**EOS:** `#{EOS}`")
  end

  def raw(at, content)
    @next_id += 1
    { "id" => @next_id.to_s, "timestamp" => at.iso8601(3), "content" => content }
  end
end
