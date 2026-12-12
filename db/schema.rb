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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_120000) do
  create_table "assessment_attempts", force: :cascade do |t|
    t.integer "assessment_id", null: false
    t.integer "user_id"
    t.string "visitor_token"
    t.integer "status", default: 0, null: false
    t.integer "current_position", default: 1, null: false
    t.integer "total_score"
    t.integer "max_score"
    t.integer "score_band_id"
    t.boolean "flagged", default: false, null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_id"], name: "index_assessment_attempts_on_assessment_id"
    t.index ["score_band_id"], name: "index_assessment_attempts_on_score_band_id"
    t.index ["user_id", "assessment_id", "completed_at"], name: "idx_on_user_id_assessment_id_completed_at_cbdd675156"
    t.index ["user_id"], name: "index_assessment_attempts_on_user_id"
    t.index ["visitor_token"], name: "index_assessment_attempts_on_visitor_token"
  end

  create_table "assessment_options", force: :cascade do |t|
    t.integer "assessment_question_id", null: false
    t.integer "position", null: false
    t.string "label", null: false
    t.integer "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_question_id", "position"], name: "idx_on_assessment_question_id_position_748c36dc86", unique: true
    t.index ["assessment_question_id"], name: "index_assessment_options_on_assessment_question_id"
  end

  create_table "assessment_questions", force: :cascade do |t|
    t.integer "assessment_id", null: false
    t.integer "assessment_subscale_id"
    t.integer "position", null: false
    t.text "prompt", null: false
    t.text "hint"
    t.integer "alert_threshold"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_id", "position"], name: "index_assessment_questions_on_assessment_id_and_position", unique: true
    t.index ["assessment_id"], name: "index_assessment_questions_on_assessment_id"
    t.index ["assessment_subscale_id"], name: "index_assessment_questions_on_assessment_subscale_id"
  end

  create_table "assessment_subscales", force: :cascade do |t|
    t.integer "assessment_id", null: false
    t.string "key", null: false
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_id", "key"], name: "index_assessment_subscales_on_assessment_id_and_key", unique: true
    t.index ["assessment_id"], name: "index_assessment_subscales_on_assessment_id"
  end

  create_table "assessments", force: :cascade do |t|
    t.string "slug", null: false
    t.string "title", null: false
    t.string "short_name", null: false
    t.text "description", null: false
    t.text "instructions", null: false
    t.text "source"
    t.integer "score_offset", default: 0, null: false
    t.string "primary_scale", default: "total", null: false
    t.integer "estimated_minutes", default: 5, null: false
    t.integer "position", default: 0, null: false
    t.boolean "published", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "score_direction", default: "lower_is_better", null: false
    t.string "form_url"
    t.index ["slug"], name: "index_assessments_on_slug", unique: true
  end

  create_table "attempt_answers", force: :cascade do |t|
    t.integer "assessment_attempt_id", null: false
    t.integer "assessment_question_id", null: false
    t.integer "assessment_option_id", null: false
    t.integer "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_attempt_id", "assessment_question_id"], name: "index_attempt_answers_uniqueness", unique: true
    t.index ["assessment_attempt_id"], name: "index_attempt_answers_on_assessment_attempt_id"
    t.index ["assessment_option_id"], name: "index_attempt_answers_on_assessment_option_id"
    t.index ["assessment_question_id"], name: "index_attempt_answers_on_assessment_question_id"
  end

  create_table "attempt_scale_scores", force: :cascade do |t|
    t.integer "assessment_attempt_id", null: false
    t.integer "assessment_subscale_id", null: false
    t.integer "score", null: false
    t.integer "max_score", null: false
    t.integer "score_band_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_attempt_id", "assessment_subscale_id"], name: "index_attempt_scale_scores_uniqueness", unique: true
    t.index ["assessment_attempt_id"], name: "index_attempt_scale_scores_on_assessment_attempt_id"
    t.index ["assessment_subscale_id"], name: "index_attempt_scale_scores_on_assessment_subscale_id"
    t.index ["score_band_id"], name: "index_attempt_scale_scores_on_score_band_id"
  end

  create_table "cognitive_distortions", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.text "description", null: false
    t.text "example"
    t.text "challenge_question"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_cognitive_distortions_on_key", unique: true
  end

  create_table "crisis_lines", force: :cascade do |t|
    t.string "name", null: false
    t.string "phone", null: false
    t.text "description"
    t.string "hours"
    t.string "region"
    t.string "url"
    t.boolean "free_of_charge", default: true, null: false
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "diary_keys", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "password_salt", null: false
    t.string "password_wrapped_key", null: false
    t.string "recovery_salt", null: false
    t.string "recovery_wrapped_key", null: false
    t.integer "kdf_iterations", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_diary_keys_on_user_id", unique: true
  end

  create_table "journal_entries", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "kind", default: 0, null: false
    t.date "entry_on", null: false
    t.integer "mood"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "payload"
    t.index ["user_id", "entry_on"], name: "index_journal_entries_on_user_id_and_entry_on"
    t.index ["user_id"], name: "index_journal_entries_on_user_id"
  end

  create_table "playthrough_steps", force: :cascade do |t|
    t.integer "playthrough_id", null: false
    t.integer "story_node_id", null: false
    t.integer "story_choice_id", null: false
    t.json "stats_after", default: {}, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["playthrough_id"], name: "index_playthrough_steps_on_playthrough_id"
    t.index ["story_choice_id"], name: "index_playthrough_steps_on_story_choice_id"
    t.index ["story_node_id"], name: "index_playthrough_steps_on_story_node_id"
  end

  create_table "playthroughs", force: :cascade do |t|
    t.integer "story_id", null: false
    t.integer "user_id"
    t.string "visitor_token"
    t.integer "current_node_id", null: false
    t.json "stats", default: {}, null: false
    t.integer "status", default: 0, null: false
    t.integer "steps_count", default: 0, null: false
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["current_node_id"], name: "index_playthroughs_on_current_node_id"
    t.index ["story_id"], name: "index_playthroughs_on_story_id"
    t.index ["user_id"], name: "index_playthroughs_on_user_id"
    t.index ["visitor_token"], name: "index_playthroughs_on_visitor_token"
  end

  create_table "score_bands", force: :cascade do |t|
    t.integer "assessment_id", null: false
    t.integer "assessment_subscale_id"
    t.integer "min_score", null: false
    t.integer "max_score", null: false
    t.integer "severity", default: 0, null: false
    t.string "label", null: false
    t.text "description"
    t.text "recommendation"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_id"], name: "index_score_bands_on_assessment_id"
    t.index ["assessment_subscale_id"], name: "index_score_bands_on_assessment_subscale_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "stories", force: :cascade do |t|
    t.string "slug", null: false
    t.string "title", null: false
    t.integer "mode", default: 0, null: false
    t.string "condition", null: false
    t.text "summary", null: false
    t.text "content_warning"
    t.string "cover_image"
    t.string "start_node_key", null: false
    t.integer "estimated_minutes", default: 10, null: false
    t.integer "position", default: 0, null: false
    t.boolean "published", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_stories_on_slug", unique: true
  end

  create_table "story_choices", force: :cascade do |t|
    t.integer "story_node_id", null: false
    t.integer "target_node_id", null: false
    t.integer "cognitive_distortion_id"
    t.integer "position", default: 0, null: false
    t.string "label", null: false
    t.json "effects", default: {}, null: false
    t.json "requirements", default: {}, null: false
    t.integer "quality", default: 1, null: false
    t.text "feedback"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cognitive_distortion_id"], name: "index_story_choices_on_cognitive_distortion_id"
    t.index ["story_node_id"], name: "index_story_choices_on_story_node_id"
    t.index ["target_node_id"], name: "index_story_choices_on_target_node_id"
  end

  create_table "story_nodes", force: :cascade do |t|
    t.integer "story_id", null: false
    t.string "key", null: false
    t.string "speaker"
    t.text "body", null: false
    t.string "scene_image"
    t.text "insight"
    t.integer "ending_kind"
    t.string "ending_title"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["story_id", "key"], name: "index_story_nodes_on_story_id_and_key", unique: true
    t.index ["story_id"], name: "index_story_nodes_on_story_id"
  end

  create_table "story_stats", force: :cascade do |t|
    t.integer "story_id", null: false
    t.string "key", null: false
    t.string "label", null: false
    t.integer "initial_value", default: 5, null: false
    t.integer "min_value", default: 0, null: false
    t.integer "max_value", default: 10, null: false
    t.integer "polarity", default: 0, null: false
    t.string "color", default: "lamp", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["story_id", "key"], name: "index_story_stats_on_story_id_and_key", unique: true
    t.index ["story_id"], name: "index_story_stats_on_story_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "display_name"
    t.string "time_zone", default: "Europe/Moscow", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "assessment_attempts", "assessments"
  add_foreign_key "assessment_attempts", "score_bands"
  add_foreign_key "assessment_attempts", "users"
  add_foreign_key "assessment_options", "assessment_questions"
  add_foreign_key "assessment_questions", "assessment_subscales"
  add_foreign_key "assessment_questions", "assessments"
  add_foreign_key "assessment_subscales", "assessments"
  add_foreign_key "attempt_answers", "assessment_attempts"
  add_foreign_key "attempt_answers", "assessment_options"
  add_foreign_key "attempt_answers", "assessment_questions"
  add_foreign_key "attempt_scale_scores", "assessment_attempts"
  add_foreign_key "attempt_scale_scores", "assessment_subscales"
  add_foreign_key "attempt_scale_scores", "score_bands"
  add_foreign_key "diary_keys", "users"
  add_foreign_key "journal_entries", "users"
  add_foreign_key "playthrough_steps", "playthroughs"
  add_foreign_key "playthrough_steps", "story_choices"
  add_foreign_key "playthrough_steps", "story_nodes"
  add_foreign_key "playthroughs", "stories"
  add_foreign_key "playthroughs", "story_nodes", column: "current_node_id"
  add_foreign_key "playthroughs", "users"
  add_foreign_key "score_bands", "assessment_subscales"
  add_foreign_key "score_bands", "assessments"
  add_foreign_key "sessions", "users"
  add_foreign_key "story_choices", "cognitive_distortions"
  add_foreign_key "story_choices", "story_nodes"
  add_foreign_key "story_choices", "story_nodes", column: "target_node_id"
  add_foreign_key "story_nodes", "stories"
  add_foreign_key "story_stats", "stories"
end
