require "test_helper"

class PlayerTest < ActiveSupport::TestCase
  setup do
    @player = Player.create!(eos_id: "a" * 32, in_game_name: "Testeur")
  end

  test "connect! met à jour la dernière activité, la session, la tribu et l'appartenance" do
    freeze_time do
      @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")

      tribe = Tribe.find_by!(map_name: "TheIsland_WP", ark_tribe_id: 2)
      assert_equal "Bidule", tribe.name
      assert_equal Time.current, tribe.last_seen_at
      assert_equal Time.current, @player.reload.last_seen_at
      assert_equal Time.current, @player.tribe_memberships.sole.last_seen_at
      assert @player.online?
      assert_equal "TheIsland_WP", @player.current_map
    end
  end

  test "connect! suit le renommage d'une tribu" do
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule Reloaded")

    assert_equal 1, Tribe.count
    assert_equal "Bidule Reloaded", Tribe.sole.name
  end

  test "une même tribu partagée par plusieurs joueurs n'est créée qu'une fois" do
    other = Player.create!(eos_id: "b" * 32, in_game_name: "Copain")
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")
    other.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")

    assert_equal 1, Tribe.count
    assert_equal [@player, other].sort, Tribe.sole.players.sort
  end

  test "le même ID de tribu sur deux maps donne deux tribus distinctes" do
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")
    @player.connect!("TheCenter_WP", ark_tribe_id: "2", tribe_name: "Truc")

    assert_equal 2, Tribe.count
    assert_equal "Bidule, Truc", @player.tribe_names
  end

  test "changer de tribu sur une map retire l'ancienne appartenance sur cette map uniquement" do
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")
    @player.connect!("TheCenter_WP", ark_tribe_id: "3", tribe_name: "Truc")
    @player.connect!("TheIsland_WP", ark_tribe_id: "7", tribe_name: "Nouvelle")

    assert_equal %w[Nouvelle Truc], @player.tribes.map(&:name).sort
    # L'ancienne tribu reste suivie (elle peut avoir d'autres membres ou être à nettoyer)
    assert Tribe.exists?(map_name: "TheIsland_WP", ark_tribe_id: 2)
  end

  test "un TribeId à 0 (connexion sur une map sans perso) ne touche à aucune tribu" do
    travel_to 2.days.ago do
      @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")
    end
    tribe_seen_at = Tribe.sole.last_seen_at

    freeze_time do
      @player.connect!("LostColony_WP", ark_tribe_id: "0", tribe_name: "")

      assert_equal %w[Bidule], @player.tribes.map(&:name)
      assert_equal 1, Tribe.count
      assert_equal tribe_seen_at, Tribe.sole.last_seen_at
      # Le joueur est bien actif sur le cluster et en ligne sur la nouvelle map
      assert_equal Time.current, @player.reload.last_seen_at
      assert_equal "LostColony_WP", @player.current_map
    end
  end

  test "un TribeId vide ou invalide ne touche à aucune tribu" do
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")

    [nil, "", "abc", "-5"].each do |invalid|
      @player.connect!("TheIsland_WP", ark_tribe_id: invalid, tribe_name: "X")
    end

    assert_equal %w[Bidule], @player.reload.tribes.map(&:name)
  end

  test "disconnect! met à jour la dernière activité" do
    @player.connect!("TheIsland_WP")

    travel 3.hours do
      @player.disconnect!
      assert_equal Time.current.to_i, @player.reload.last_seen_at.to_i
      assert_not @player.online?
    end
  end

  test "supprimer un joueur supprime ses appartenances mais pas les tribus" do
    @player.connect!("TheIsland_WP", ark_tribe_id: "2", tribe_name: "Bidule")

    @player.destroy

    assert_equal 0, TribeMembership.count
    assert_equal 1, Tribe.count
  end
end
