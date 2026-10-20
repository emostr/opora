class CreateAssessments < ActiveRecord::Migration[8.1]
  def change
    # ---------- Контент: методики ----------
    create_table :assessments do |t|
      t.string :slug, null: false
      t.string :title, null: false
      t.string :short_name, null: false
      t.text :description, null: false
      t.text :instructions, null: false
      t.text :source
      t.integer :score_offset, null: false, default: 0
      # "total" — главный результат по сумме; "subscales" — каждая субшкала оценивается отдельно (HADS)
      t.string :primary_scale, null: false, default: "total"
      t.integer :estimated_minutes, null: false, default: 5
      t.integer :position, null: false, default: 0
      t.boolean :published, null: false, default: true

      t.timestamps
    end
    add_index :assessments, :slug, unique: true

    create_table :assessment_subscales do |t|
      t.references :assessment, null: false, foreign_key: true
      t.string :key, null: false
      t.string :title, null: false
      t.text :description
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :assessment_subscales, [ :assessment_id, :key ], unique: true

    create_table :assessment_questions do |t|
      t.references :assessment, null: false, foreign_key: true
      t.references :assessment_subscale, foreign_key: true
      t.integer :position, null: false
      t.text :prompt, null: false
      t.text :hint
      # Если балл ответа >= порога — показываем экстренный блок помощи (например, пункт BDI о суициде)
      t.integer :alert_threshold

      t.timestamps
    end
    add_index :assessment_questions, [ :assessment_id, :position ], unique: true

    create_table :assessment_options do |t|
      t.references :assessment_question, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :label, null: false
      t.integer :value, null: false

      t.timestamps
    end
    add_index :assessment_options, [ :assessment_question_id, :position ], unique: true

    # Интерпретация баллов. assessment_subscale_id = NULL — диапазон для общего балла.
    create_table :score_bands do |t|
      t.references :assessment, null: false, foreign_key: true
      t.references :assessment_subscale, foreign_key: true
      t.integer :min_score, null: false
      t.integer :max_score, null: false
      t.integer :severity, null: false, default: 0
      t.string :label, null: false
      t.text :description
      t.text :recommendation

      t.timestamps
    end

    # ---------- Пользовательские данные: прохождения ----------
    create_table :assessment_attempts do |t|
      t.references :assessment, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.string :visitor_token
      t.integer :status, null: false, default: 0
      t.integer :current_position, null: false, default: 1
      t.integer :total_score
      t.integer :max_score
      t.references :score_band, foreign_key: true
      t.boolean :flagged, null: false, default: false
      t.datetime :completed_at

      t.timestamps
    end
    add_index :assessment_attempts, :visitor_token
    add_index :assessment_attempts, [ :user_id, :assessment_id, :completed_at ]

    create_table :attempt_answers do |t|
      t.references :assessment_attempt, null: false, foreign_key: true
      t.references :assessment_question, null: false, foreign_key: true
      t.references :assessment_option, null: false, foreign_key: true
      t.integer :value, null: false

      t.timestamps
    end
    add_index :attempt_answers, [ :assessment_attempt_id, :assessment_question_id ], unique: true, name: "index_attempt_answers_uniqueness"

    # Снимок баллов по субшкалам на момент завершения — основа графиков динамики
    create_table :attempt_scale_scores do |t|
      t.references :assessment_attempt, null: false, foreign_key: true
      t.references :assessment_subscale, null: false, foreign_key: true
      t.integer :score, null: false
      t.integer :max_score, null: false
      t.references :score_band, foreign_key: true

      t.timestamps
    end
    add_index :attempt_scale_scores, [ :assessment_attempt_id, :assessment_subscale_id ], unique: true, name: "index_attempt_scale_scores_uniqueness"
  end
end
