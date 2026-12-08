class AddLastSeenAtToPlayers < ActiveRecord::Migration[7.1]
  def up
    # Dernière activité du joueur sur l'ensemble du cluster
    add_column :players, :last_seen_at, :datetime
    add_index :players, :last_seen_at

    # Reprise : maintenant pour les joueurs en ligne, sinon la dernière mise à jour de leur session
    execute <<~SQL
      UPDATE players
      SET last_seen_at = CASE WHEN game_sessions.online THEN NOW() ELSE game_sessions.updated_at END
      FROM game_sessions
      WHERE game_sessions.player_id = players.id
    SQL

    # Reprise des tribus : on ne connaît que la tribu de la map de la session actuelle.
    # Les ID vides, non numériques ou à 0 (pas de perso sur la map) sont ignorés.
    # Le CASE garantit que le cast n'est jamais tenté sur une valeur non numérique.
    parsed_tribe_id = "CASE WHEN players.tribe_id ~ '^[0-9]{1,18}$' THEN players.tribe_id::bigint END"

    execute <<~SQL
      INSERT INTO tribes (map_name, ark_tribe_id, name, last_seen_at, created_at, updated_at)
      SELECT DISTINCT ON (game_sessions.map_name, #{parsed_tribe_id})
             game_sessions.map_name, #{parsed_tribe_id}, players.tribe_name,
             players.last_seen_at, NOW(), NOW()
      FROM players
      JOIN game_sessions ON game_sessions.player_id = players.id
      WHERE game_sessions.map_name IS NOT NULL
        AND #{parsed_tribe_id} > 0
      ORDER BY game_sessions.map_name, #{parsed_tribe_id}, players.last_seen_at DESC NULLS LAST
    SQL

    execute <<~SQL
      INSERT INTO tribe_memberships (player_id, tribe_id, last_seen_at, created_at, updated_at)
      SELECT players.id, tribes.id, players.last_seen_at, NOW(), NOW()
      FROM players
      JOIN game_sessions ON game_sessions.player_id = players.id
      JOIN tribes ON tribes.map_name = game_sessions.map_name
                 AND tribes.ark_tribe_id = #{parsed_tribe_id}
    SQL
  end

  def down
    execute "DELETE FROM tribe_memberships"
    execute "DELETE FROM tribes"
    remove_column :players, :last_seen_at
  end
end
