require "test_helper"

class TribeTest < ActiveSupport::TestCase
  test "parse_ark_id n'accepte que les ID strictement positifs" do
    assert_equal 42, Tribe.parse_ark_id("42")
    assert_equal 42, Tribe.parse_ark_id(" 42 ")
    assert_equal 42, Tribe.parse_ark_id(42)
    [nil, "", "0", "-3", "abc", "12abc", "99999999999999999999"].each do |value|
      assert_nil Tribe.parse_ark_id(value), "#{value.inspect} devrait être ignoré"
    end
  end

  test "map_css_class et formatted_map_name" do
    tribe = Tribe.new(map_name: "LostColony_WP")
    assert_equal "lost-colony", tribe.map_css_class
    assert_equal "Lost Colony", tribe.formatted_map_name
  end

  test "inactive_on_cluster signale une tribu dont aucun membre n'est actif sur le cluster" do
    old = player("old", seen: 2.months.ago)
    tribe = tribe("Ragnarok_WP", 4242, seen: 2.months.ago, members: [old])

    assert_equal [tribe], Tribe.inactive_on_cluster.to_a
  end

  test "inactive_on_cluster ignore une tribu inactive sur sa map dont les membres jouent ailleurs" do
    a = player("a", seen: 1.hour.ago)
    b = player("b", seen: 3.months.ago)
    tribe("TheIsland_WP", 2, name: "Bidule", seen: 2.months.ago, members: [a, b])
    tribe("TheCenter_WP", 3, name: "Truc", seen: 1.hour.ago, members: [a, b])

    assert_empty Tribe.inactive_on_cluster
  end

  test "inactive_on_cluster ignore une tribu vue récemment sur sa map, même sans membre connu" do
    tribe("TheIsland_WP", 5, seen: 2.days.ago, members: [])

    assert_empty Tribe.inactive_on_cluster
  end

  test "inactive_on_cluster signale une tribu ancienne sans aucun membre" do
    empty = tribe("TheIsland_WP", 6, seen: 2.months.ago, members: [])

    assert_equal [empty], Tribe.inactive_on_cluster.to_a
  end

  test "inactive_on_cluster accepte une autre période" do
    old = player("old", seen: 10.days.ago)
    t = tribe("TheIsland_WP", 7, seen: 10.days.ago, members: [old])

    assert_empty Tribe.inactive_on_cluster
    assert_equal [t], Tribe.inactive_on_cluster(1.week.ago).to_a
  end

  test "last_member_seen_at renvoie la dernière activité d'un membre sur le cluster" do
    recent = player("recent", seen: 1.day.ago)
    t = tribe("TheIsland_WP", 8, seen: 2.months.ago, members: [player("old", seen: 2.months.ago), recent])

    assert_equal recent.last_seen_at.to_i, t.last_member_seen_at.to_i
  end

  private

  def player(name, seen:)
    Player.create!(eos_id: name.ljust(32, "0"), in_game_name: name, last_seen_at: seen)
  end

  def tribe(map_name, ark_tribe_id, seen:, members:, name: "Tribu #{ark_tribe_id}")
    Tribe.create!(map_name: map_name, ark_tribe_id: ark_tribe_id, name: name, last_seen_at: seen).tap do |t|
      members.each { |m| t.tribe_memberships.create!(player: m) }
    end
  end
end
