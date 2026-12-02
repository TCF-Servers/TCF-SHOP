require "test_helper"
require "minitest/mock"

class MonthlyRewardDistributorTest < ActiveSupport::TestCase
  setup do
    @month = Date.new(2026, 11, 1)
    @user = User.create!(email: "sa@example.com", password: "password123", role: :superadmin)
    [[1, 1000], [2, 500], [3, 250]].each { |rank, points| MonthlyRewardTier.create!(rank: rank, points: points) }
  end

  def player_with_votes(name, count, valid: true, at: @month + 10.days)
    player = Player.create!(in_game_name: name, eos_id: SecureRandom.hex(16))
    count.times { player.votes.create!(points_awarded: 150, vote_valid: valid, processed: true, created_at: at) }
    player
  end

  def rcon_stub(success: true, calls: nil)
    lambda do |command, **kwargs|
      calls << [command, kwargs] if calls
      RconExecution.create!(user: kwargs[:user], player: kwargs[:player], map: kwargs[:map_name] || "TheIsland_WP",
                            full_command: command, response: success ? "OK" : "Timeout", success: success)
    end
  end

  test "dense ranking: ties share the same rank and the same reward" do
    a = player_with_votes("Alpha", 5)
    b = player_with_votes("Bravo", 4)
    c = player_with_votes("Charlie", 4)
    d = player_with_votes("Delta", 3)

    preview = MonthlyRewardDistributor.preview(@month)

    assert_equal [[a, 1, 1000], [b, 2, 500], [c, 2, 500], [d, 3, 250]],
                 preview.map { |e| [e.player, e.rank, e.points] }
    assert_equal [5, 4, 4, 3], preview.map(&:vote_count)
  end

  test "only the first 10 ranks are rewarded and ranks without tier get nothing" do
    (1..10).each { |rank| MonthlyRewardTier.find_or_create_by!(rank: rank) { |t| t.points = 10 } }
    players = (1..12).map { |i| player_with_votes("P#{i}", 13 - i) }

    ranking = MonthlyRewardDistributor.ranking(@month).to_a
    assert_equal players.first(10).map(&:id), ranking.map(&:id)

    MonthlyRewardTier.where(rank: 3..10).delete_all
    assert_equal [1, 2], MonthlyRewardDistributor.preview(@month).map(&:rank)
  end

  test "ignores invalid votes, votes outside the month, players without eos_id and banned players" do
    good = player_with_votes("Good", 2)
    player_with_votes("Invalid", 5, valid: false)
    player_with_votes("OtherMonth", 5, at: @month + 1.month + 1.day)
    no_eos = Player.create!(in_game_name: "NoEos")
    3.times { no_eos.votes.create!(points_awarded: 150, vote_valid: true, created_at: @month + 2.days) }
    banned = player_with_votes("Banned", 9)
    BannedPlayer.create!(eos_id: banned.eos_id)

    assert_equal [good], MonthlyRewardDistributor.preview(@month).map(&:player)
  end

  test "counts votes cast on the last day of the month" do
    late = player_with_votes("Late", 2, at: @month.end_of_month.in_time_zone.change(hour: 23, min: 30))
    early = player_with_votes("Early", 1, at: @month.in_time_zone.change(hour: 0, min: 5))

    preview = MonthlyRewardDistributor.preview(@month)
    assert_equal [[late, 2], [early, 1]], preview.map { |e| [e.player, e.vote_count] }
  end

  test "distribute! sends AddPoints for every rewarded player and records the outcome" do
    a = player_with_votes("Alpha", 3)
    b = player_with_votes("Bravo", 3)
    calls = []

    distribution = RconDispatcher.stub(:execute_and_log, rcon_stub(calls: calls)) do
      MonthlyRewardDistributor.distribute!(month: @month + 5.days, user: @user)
    end

    assert_equal @month, distribution.month
    assert_equal @user, distribution.distributed_by
    assert_equal ["AddPoints #{a.eos_id} 1000", "AddPoints #{b.eos_id} 1000"].sort, calls.map(&:first).sort
    assert distribution.monthly_rewards.all?(&:sent?)
    assert_equal [1, 1], distribution.monthly_rewards.map(&:rank)
  end

  test "distribute! refuses a second distribution of the same month" do
    player_with_votes("Alpha", 3)
    RconDispatcher.stub(:execute_and_log, rcon_stub) do
      MonthlyRewardDistributor.distribute!(month: @month, user: @user)
      assert_raises(MonthlyRewardDistributor::Error) do
        MonthlyRewardDistributor.distribute!(month: @month, user: @user)
      end
    end
    assert_equal 1, MonthlyRewardDistribution.count
  end

  test "distribute! refuses when the tier list is empty or nobody is eligible" do
    assert_raises(MonthlyRewardDistributor::Error) { MonthlyRewardDistributor.distribute!(month: @month, user: @user) }

    player_with_votes("Alpha", 3)
    MonthlyRewardTier.delete_all
    assert_raises(MonthlyRewardDistributor::Error) { MonthlyRewardDistributor.distribute!(month: @month, user: @user) }
    assert_equal 0, MonthlyRewardDistribution.count
  end

  test "failed RCON deliveries can be retried" do
    player_with_votes("Alpha", 3)

    distribution = RconDispatcher.stub(:execute_and_log, rcon_stub(success: false)) do
      MonthlyRewardDistributor.distribute!(month: @month, user: @user)
    end
    reward = distribution.monthly_rewards.first
    assert reward.failed?
    assert_equal "Timeout", reward.rcon_response

    calls = []
    RconDispatcher.stub(:execute_and_log, rcon_stub(calls: calls)) do
      MonthlyRewardDistributor.retry_failed!(distribution, @user)
    end
    assert reward.reload.sent?
    assert_not_nil reward.sent_at
    assert_equal 1, calls.size
  end
end
