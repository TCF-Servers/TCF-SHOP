class MonthlyRewardTier < ApplicationRecord
  MAX_RANK = 10

  validates :rank, presence: true, uniqueness: true,
                   numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: MAX_RANK }
  validates :points, presence: true, numericality: { only_integer: true, greater_than: 0 }

  scope :ordered, -> { order(:rank) }

  # { rank => points }
  def self.points_by_rank
    ordered.pluck(:rank, :points).to_h
  end
end
