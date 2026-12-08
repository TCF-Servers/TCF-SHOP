# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2026_12_08_100004) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_trgm"
  enable_extension "plpgsql"

  create_table "banned_players", force: :cascade do |t|
    t.string "eos_id", null: false
    t.text "reason"
    t.datetime "expires_at"
    t.bigint "banned_by_id"
    t.bigint "player_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["banned_by_id"], name: "index_banned_players_on_banned_by_id"
    t.index ["eos_id"], name: "index_banned_players_on_eos_id", unique: true
    t.index ["expires_at"], name: "index_banned_players_on_expires_at"
    t.index ["player_id"], name: "index_banned_players_on_player_id"
  end

  create_table "game_sessions", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "map_name"
    t.boolean "online", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_game_sessions_on_player_id", unique: true
  end

  create_table "monthly_reward_distributions", force: :cascade do |t|
    t.date "month", null: false
    t.bigint "distributed_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["distributed_by_id"], name: "index_monthly_reward_distributions_on_distributed_by_id"
    t.index ["month"], name: "index_monthly_reward_distributions_on_month", unique: true
  end

  create_table "monthly_reward_tiers", force: :cascade do |t|
    t.integer "rank", null: false
    t.integer "points", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rank"], name: "index_monthly_reward_tiers_on_rank", unique: true
  end

  create_table "monthly_rewards", force: :cascade do |t|
    t.bigint "monthly_reward_distribution_id", null: false
    t.bigint "player_id"
    t.string "eos_id", null: false
    t.string "in_game_name"
    t.integer "rank", null: false
    t.integer "votes_count", null: false
    t.integer "points", null: false
    t.integer "status", default: 0, null: false
    t.text "rcon_response"
    t.datetime "sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["monthly_reward_distribution_id", "player_id"], name: "index_monthly_rewards_on_distribution_and_player", unique: true
    t.index ["monthly_reward_distribution_id"], name: "index_monthly_rewards_on_monthly_reward_distribution_id"
    t.index ["player_id"], name: "index_monthly_rewards_on_player_id"
    t.index ["status"], name: "index_monthly_rewards_on_status"
  end

  create_table "players", force: :cascade do |t|
    t.string "platform_name"
    t.string "in_game_name"
    t.string "eos_id"
    t.string "discord_name"
    t.string "discord_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "votes_count"
    t.datetime "last_seen_at"
    t.index ["eos_id"], name: "index_players_on_eos_id", unique: true
    t.index ["last_seen_at"], name: "index_players_on_last_seen_at"
  end

  create_table "rcon_command_templates", force: :cascade do |t|
    t.string "name", null: false
    t.string "command_template", null: false
    t.text "description"
    t.integer "required_role", default: 1, null: false
    t.boolean "requires_player", default: true, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enabled"], name: "index_rcon_command_templates_on_enabled"
    t.index ["name"], name: "index_rcon_command_templates_on_name", unique: true
  end

  create_table "rcon_executions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "player_id"
    t.bigint "rcon_command_template_id"
    t.string "map", null: false
    t.string "full_command", null: false
    t.text "response"
    t.boolean "success", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_rcon_executions_on_created_at"
    t.index ["player_id"], name: "index_rcon_executions_on_player_id"
    t.index ["rcon_command_template_id"], name: "index_rcon_executions_on_rcon_command_template_id"
    t.index ["success"], name: "index_rcon_executions_on_success"
    t.index ["user_id"], name: "index_rcon_executions_on_user_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.text "channel"
    t.text "payload"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "tribe_memberships", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "tribe_id", null: false
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "tribe_id"], name: "index_tribe_memberships_on_player_id_and_tribe_id", unique: true
    t.index ["tribe_id"], name: "index_tribe_memberships_on_tribe_id"
  end

  create_table "tribes", force: :cascade do |t|
    t.string "map_name", null: false
    t.bigint "ark_tribe_id", null: false
    t.string "name"
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_seen_at"], name: "index_tribes_on_last_seen_at"
    t.index ["map_name", "ark_tribe_id"], name: "index_tribes_on_map_name_and_ark_tribe_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", default: 0, null: false
    t.bigint "player_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["player_id"], name: "index_users_on_player_id", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "votes", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "source", default: "topserveur"
    t.integer "points_awarded", default: 100
    t.boolean "processed", default: false
    t.string "map_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "vote_valid"
    t.index ["player_id", "created_at"], name: "index_votes_on_player_id_and_created_at"
    t.index ["player_id"], name: "index_votes_on_player_id"
    t.index ["vote_valid"], name: "index_votes_on_vote_valid"
  end

  add_foreign_key "banned_players", "players", on_delete: :nullify
  add_foreign_key "banned_players", "users", column: "banned_by_id", on_delete: :nullify
  add_foreign_key "game_sessions", "players"
  add_foreign_key "monthly_reward_distributions", "users", column: "distributed_by_id", on_delete: :nullify
  add_foreign_key "monthly_rewards", "monthly_reward_distributions", on_delete: :cascade
  add_foreign_key "monthly_rewards", "players", on_delete: :nullify
  add_foreign_key "rcon_executions", "players"
  add_foreign_key "rcon_executions", "rcon_command_templates"
  add_foreign_key "rcon_executions", "users"
  add_foreign_key "tribe_memberships", "players", on_delete: :cascade
  add_foreign_key "tribe_memberships", "tribes", on_delete: :cascade
  add_foreign_key "users", "players"
  add_foreign_key "votes", "players"
end
