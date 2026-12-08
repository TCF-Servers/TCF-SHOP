require "test_helper"

class Admin::TribesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = User.create!(email: "admin@example.com", password: "password123", role: :admin)
    sign_in @admin

    old = Player.create!(eos_id: "o" * 32, in_game_name: "OldTimer", last_seen_at: 2.months.ago)
    active = Player.create!(eos_id: "a" * 32, in_game_name: "Actif", last_seen_at: 1.hour.ago)

    @dodos = create_tribe("Ragnarok_WP", 4242, "Vieux Dodos", 2.months.ago, [old])
    @bidule = create_tribe("TheIsland_WP", 2, "Bidule", 2.months.ago, [active])
    @truc = create_tribe("TheCenter_WP", 3, "Truc", 1.hour.ago, [active])
  end

  test "index liste par défaut les tribus à nettoyer uniquement" do
    get admin_tribes_path

    assert_response :success
    assert_select "##{dom_id(@dodos)}"
    assert_select "##{dom_id(@bidule)}", count: 0
    assert_select "##{dom_id(@truc)}", count: 0
  end

  test "index peut lister toutes les tribus et filtrer par map" do
    get admin_tribes_path(filter: "all")
    assert_select "tbody tr[id^=tribe_]", count: 3

    get admin_tribes_path(filter: "all", map: "TheIsland_WP")
    assert_select "tbody tr[id^=tribe_]", count: 1
    assert_select "##{dom_id(@bidule)}"
  end

  test "destroy retire la tribu du suivi" do
    assert_difference -> { Tribe.count }, -1 do
      delete admin_tribe_path(@dodos), as: :turbo_stream
    end

    assert_response :success
    assert_equal 0, @dodos.tribe_memberships.count
    assert Player.exists?(in_game_name: "OldTimer")
  end

  test "un non-admin n'a pas accès" do
    sign_out @admin
    sign_in User.create!(email: "joe@example.com", password: "password123", role: :user)

    get admin_tribes_path
    assert_redirected_to root_path

    assert_no_difference -> { Tribe.count } do
      delete admin_tribe_path(@dodos)
    end
  end

  private

  def dom_id(record)
    ActionView::RecordIdentifier.dom_id(record)
  end

  def create_tribe(map_name, ark_tribe_id, name, seen, members)
    Tribe.create!(map_name: map_name, ark_tribe_id: ark_tribe_id, name: name, last_seen_at: seen).tap do |t|
      members.each { |m| t.tribe_memberships.create!(player: m) }
    end
  end
end
