class CreateTribes < ActiveRecord::Migration[7.1]
  def change
    # Une tribu n'existe que sur la save d'une map : son identité est (map, ID ARK)
    create_table :tribes do |t|
      t.string :map_name, null: false
      t.bigint :ark_tribe_id, null: false
      t.string :name
      t.datetime :last_seen_at

      t.timestamps
    end

    add_index :tribes, [:map_name, :ark_tribe_id], unique: true
    add_index :tribes, :last_seen_at
  end
end
