class CreateMonthlyRewards < ActiveRecord::Migration[7.1]
  def change
    create_table :monthly_rewards do |t|
      t.references :monthly_reward_distribution, null: false, foreign_key: { on_delete: :cascade }
      t.references :player, foreign_key: { on_delete: :nullify }
      t.string :eos_id, null: false
      t.string :in_game_name
      t.integer :rank, null: false
      t.integer :votes_count, null: false
      t.integer :points, null: false
      t.integer :status, null: false, default: 0
      t.text :rcon_response
      t.datetime :sent_at

      t.timestamps
    end

    add_index :monthly_rewards, [:monthly_reward_distribution_id, :player_id], unique: true,
                                                                              name: "index_monthly_rewards_on_distribution_and_player"
    add_index :monthly_rewards, :status
  end
end
