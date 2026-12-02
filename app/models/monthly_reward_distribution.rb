class MonthlyRewardDistribution < ApplicationRecord
  belongs_to :distributed_by, class_name: "User", optional: true
  has_many :monthly_rewards, -> { order(:rank, :in_game_name) }, dependent: :destroy

  validates :month, presence: true, uniqueness: true

  before_validation :normalize_month

  scope :recent, -> { order(month: :desc) }

  def total_points
    monthly_rewards.sum(:points)
  end

  def failed_count
    monthly_rewards.failed.count
  end

  private

  def normalize_month
    self.month = month&.beginning_of_month
  end
end
