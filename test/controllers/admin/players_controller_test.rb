require "test_helper"

class Admin::PlayersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = User.create!(email: "admin@example.com", password: "password123", role: :admin)
    sign_in @admin

    @online = Player.create!(eos_id: "eos_online", in_game_name: "Zelda", votes_count: 5)
    add_tribe(@online, "TheIsland_WP", 1, "Alpha")
    @online.create_game_session!(online: true, map_name: "TheIsland_WP")

    @recent = Player.create!(eos_id: "eos_recent", in_game_name: "alpha", votes_count: 12)
    add_tribe(@recent, "TheIsland_WP", 2, "Gamma")
    @recent.create_game_session!(online: false, map_name: "TheIsland_WP", updated_at: 2.hours.ago)

    @old = Player.create!(eos_id: "eos_old", in_game_name: "Mario", votes_count: nil)
    @old.create_game_session!(online: false, map_name: "TheIsland_WP", updated_at: 40.days.ago)

    @never = Player.create!(eos_id: "eos_never", in_game_name: "Bowser", votes_count: 1)
    # Tribus sur deux maps : le tri se fait sur le premier nom alphabétique ("Beta")
    add_tribe(@never, "TheCenter_WP", 3, "Beta")
    add_tribe(@never, "Ragnarok_WP", 4, "Omega")
  end

  test "tri par pseudo croissant, insensible à la casse" do
    get admin_players_path(sort: "name", direction: "asc")

    assert_response :success
    assert_order %w[alpha Bowser Mario Zelda]
  end

  test "tri par pseudo décroissant" do
    get admin_players_path(sort: "name", direction: "desc")

    assert_response :success
    assert_order %w[Zelda Mario Bowser alpha]
  end

  test "tri par votes décroissant, votes nuls traités comme zéro" do
    get admin_players_path(sort: "votes", direction: "desc")

    assert_response :success
    assert_order %w[alpha Zelda Bowser Mario]
  end

  test "tri par tribu met les tribus vides à la fin" do
    get admin_players_path(sort: "tribe", direction: "asc")

    assert_response :success
    assert_order %w[Zelda Bowser alpha Mario]
  end

  test "tri par statut décroissant : en ligne, vu récemment, vu il y a longtemps, jamais connecté" do
    get admin_players_path(sort: "status", direction: "desc")

    assert_response :success
    assert_order %w[Zelda alpha Mario Bowser]
  end

  test "tri par statut croissant inverse l'ordre" do
    get admin_players_path(sort: "status", direction: "asc")

    assert_response :success
    assert_order %w[Bowser Mario alpha Zelda]
  end

  test "un tri invalide est ignoré et garde l'ordre par défaut" do
    get admin_players_path(sort: "eos_id; DROP TABLE players", direction: "sideways")

    assert_response :success
    assert_equal "Zelda", row_names.first # en ligne d'abord
  end

  test "le tri se combine avec la recherche" do
    get admin_players_path(q: "Mario", sort: "votes", direction: "desc")

    assert_response :success
    assert_includes row_names, "Mario"
    assert_not_includes row_names, "Zelda"
  end

  test "l'en-tête actif propose la direction inverse et conserve la recherche" do
    get admin_players_path(q: "Mario", sort: "name", direction: "asc")

    assert_select "th[aria-sort=ascending] a[href=?]", admin_players_path(q: "Mario", sort: "name", direction: "desc")
    assert_select "th", text: "Actions"
    assert_select "th a", count: 6
  end

  private

  def row_names
    css_select("#players_table_body tr td:first-child span").map { |node| node.text.strip }
  end

  test "la recherche trouve un joueur par le nom d'une de ses tribus" do
    get admin_players_path(q: "Omega")

    assert_response :success
    assert_order %w[Bowser]
  end

  test "la colonne tribu liste les tribus du joueur sur toutes les maps" do
    get admin_players_path

    assert_select "##{ActionView::RecordIdentifier.dom_id(@never)} td", text: "Beta, Omega"
  end

  def add_tribe(player, map_name, ark_tribe_id, name)
    tribe = Tribe.create!(map_name: map_name, ark_tribe_id: ark_tribe_id, name: name)
    player.tribe_memberships.create!(tribe: tribe)
  end

  def assert_order(expected)
    assert_equal expected, row_names
  end
end
