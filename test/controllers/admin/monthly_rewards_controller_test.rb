require "test_helper"
require "minitest/mock"

class Admin::MonthlyRewardsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @superadmin = User.create!(email: "sa@example.com", password: "password123", role: :superadmin)
    @last_month = Time.current.last_month.to_date.beginning_of_month
  end

  def ok_execution
    lambda do |command, **kwargs|
      RconExecution.create!(user: kwargs[:user], player: kwargs[:player], map: "TheIsland_WP",
                            full_command: command, response: "OK", success: true)
    end
  end

  test "admins who are not superadmin are denied" do
    sign_in User.create!(email: "admin@example.com", password: "password123", role: :admin)

    get admin_monthly_rewards_path
    assert_redirected_to root_path

    post admin_monthly_rewards_path
    assert_redirected_to root_path
    assert_equal 0, MonthlyRewardDistribution.count
  end

  test "index shows the preview of last month with the players in the confirmation list" do
    sign_in @superadmin
    MonthlyRewardTier.create!(rank: 1, points: 1000)
    player = Player.create!(in_game_name: "Alpha", eos_id: SecureRandom.hex(16))
    player.votes.create!(points_awarded: 150, vote_valid: true, created_at: @last_month + 3.days)

    get admin_monthly_rewards_path

    assert_response :success
    assert_select "template[data-reward-confirm-target=list]"
    assert_includes response.body, "Alpha"
  end

  test "tiers updates the reward list and blank values remove a tier" do
    sign_in @superadmin
    MonthlyRewardTier.create!(rank: 3, points: 100)

    patch tiers_admin_monthly_rewards_path, params: { tiers: { "1" => "5000", "2" => "2500", "3" => "" } }

    assert_redirected_to admin_monthly_rewards_path
    assert_equal({ 1 => 5000, 2 => 2500 }, MonthlyRewardTier.points_by_rank)
  end

  test "tiers rejects invalid values without saving anything" do
    sign_in @superadmin

    patch tiers_admin_monthly_rewards_path, params: { tiers: { "1" => "5000", "2" => "-3" } }

    assert_redirected_to admin_monthly_rewards_path
    assert_equal 0, MonthlyRewardTier.count
    assert_match(/non enregistré/, flash[:alert])
  end

  test "create distributes last month's rewards" do
    sign_in @superadmin
    MonthlyRewardTier.create!(rank: 1, points: 1000)
    player = Player.create!(in_game_name: "Alpha", eos_id: SecureRandom.hex(16))
    player.votes.create!(points_awarded: 150, vote_valid: true, created_at: @last_month + 3.days)

    RconDispatcher.stub(:execute_and_log, ok_execution) do
      post admin_monthly_rewards_path
    end

    assert_redirected_to admin_monthly_rewards_path
    distribution = MonthlyRewardDistribution.last
    assert_equal @last_month, distribution.month
    assert distribution.monthly_rewards.all?(&:sent?)
    assert_match(/1 joueur/, flash[:notice])
  end

  test "create shows an alert when nothing can be distributed" do
    sign_in @superadmin
    post admin_monthly_rewards_path

    assert_redirected_to admin_monthly_rewards_path
    assert_match(/barème/i, flash[:alert])
  end

  test "retry re-sends failed rewards" do
    sign_in @superadmin
    player = Player.create!(in_game_name: "Alpha", eos_id: SecureRandom.hex(16))
    distribution = MonthlyRewardDistribution.create!(month: @last_month, distributed_by: @superadmin)
    reward = distribution.monthly_rewards.create!(player: player, eos_id: player.eos_id, in_game_name: "Alpha",
                                                  rank: 1, votes_count: 3, points: 1000, status: :failed)

    RconDispatcher.stub(:execute_and_log, ok_execution) do
      post retry_admin_monthly_reward_path(distribution)
    end

    assert_redirected_to admin_monthly_rewards_path
    assert reward.reload.sent?
  end
end
