class CreateMonthlyRewardDistributions < ActiveRecord::Migration[7.1]
  def change
    create_table :monthly_reward_distributions do |t|
      t.date :month, null: false
      t.references :distributed_by, foreign_key: { to_table: :users, on_delete: :nullify }

      t.timestamps
    end

    add_index :monthly_reward_distributions, :month, unique: true
  end
end
