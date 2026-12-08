class CreateTribeMemberships < ActiveRecord::Migration[7.1]
  def change
    create_table :tribe_memberships do |t|
      t.references :player, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :tribe, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :last_seen_at

      t.timestamps
    end

    add_index :tribe_memberships, [:player_id, :tribe_id], unique: true
  end
end
