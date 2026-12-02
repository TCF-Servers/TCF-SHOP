class MonthlyReward < ApplicationRecord
  belongs_to :monthly_reward_distribution
  belongs_to :player, optional: true

  enum status: { pending: 0, sent: 1, failed: 2 }

  validates :eos_id, :rank, :votes_count, :points, presence: true
  validates :points, numericality: { greater_than: 0 }

  def rcon_command
    "AddPoints #{eos_id} #{points}"
  end
end
