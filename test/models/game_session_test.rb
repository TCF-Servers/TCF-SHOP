require "test_helper"

class GameSessionTest < ActiveSupport::TestCase
  setup do
    @player = Player.create!(eos_id: "a" * 32, in_game_name: "Testeur")
    @session = @player.create_game_session!(online: false, map_name: "TheIsland_WP")
  end

  test "offline_duration est nil quand le joueur est en ligne" do
    @session.update!(online: true)
    assert_nil @session.offline_duration
  end

  test "offline_duration formate minutes, heures, jours, mois et années" do
    {
      5.minutes => "5min",
      (2.hours + 7.minutes) => "2h 07min",
      3.days => "3 j",
      65.days => "2 mois",
      400.days => "1 an",
      800.days => "2 ans"
    }.each do |elapsed, expected|
      @session.update_column(:updated_at, Time.current - elapsed)
      assert_equal expected, @session.offline_duration
    end
  end
end
