class CreateMonthlyRewardTiers < ActiveRecord::Migration[7.1]
  def change
    create_table :monthly_reward_tiers do |t|
      t.integer :rank, null: false
      t.integer :points, null: false

      t.timestamps
    end

    add_index :monthly_reward_tiers, :rank, unique: true
  end
end
