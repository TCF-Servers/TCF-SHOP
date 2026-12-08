class RemoveTribeColumnsFromPlayers < ActiveRecord::Migration[7.1]
  def change
    remove_column :players, :tribe_id, :string
    remove_column :players, :tribe_name, :string
  end
end
