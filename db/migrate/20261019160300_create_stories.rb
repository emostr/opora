class CreateStories < ActiveRecord::Migration[8.1]
  def change
    # ---------- Контент: игры-новеллы ----------
    create_table :stories do |t|
      t.string :slug, null: false
      t.string :title, null: false
      t.integer :mode, null: false, default: 0 # 0 — «Шаг в чужие ботинки», 1 — «Интерн-психотерапевт»
      t.string :condition, null: false
      t.text :summary, null: false
      t.text :content_warning
      t.string :cover_image
      t.string :start_node_key, null: false
      t.integer :estimated_minutes, null: false, default: 10
      t.integer :position, null: false, default: 0
      t.boolean :published, null: false, default: true

      t.timestamps
    end
    add_index :stories, :slug, unique: true

    # Скрытые шкалы: «Уровень паники», «Запас сил», «Доверие пациента»…
    create_table :story_stats do |t|
      t.references :story, null: false, foreign_key: true
      t.string :key, null: false
      t.string :label, null: false
      t.integer :initial_value, null: false, default: 5
      t.integer :min_value, null: false, default: 0
      t.integer :max_value, null: false, default: 10
      t.integer :polarity, null: false, default: 0 # 0 — чем больше, тем лучше; 1 — чем больше, тем хуже
      t.string :color, null: false, default: "lamp"
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :story_stats, [ :story_id, :key ], unique: true

    create_table :story_nodes do |t|
      t.references :story, null: false, foreign_key: true
      t.string :key, null: false
      t.string :speaker
      t.text :body, null: false
      t.string :scene_image
      t.text :insight            # психообразовательная врезка «Что здесь происходит»
      t.integer :ending_kind     # NULL — не концовка; 0 — светлая, 1 — нейтральная, 2 — тяжёлая
      t.string :ending_title

      t.timestamps
    end
    add_index :story_nodes, [ :story_id, :key ], unique: true

    create_table :story_choices do |t|
      t.references :story_node, null: false, foreign_key: true
      t.references :target_node, null: false, foreign_key: { to_table: :story_nodes }
      t.references :cognitive_distortion, foreign_key: true # какое искажение «распознаёт» этот выбор (режим Интерна)
      t.integer :position, null: false, default: 0
      t.string :label, null: false
      t.json :effects, null: false, default: {}       # {"panic": 2, "energy": -1}
      t.json :requirements, null: false, default: {}  # {"energy": {"min": 3}} — иначе выбор недоступен
      t.integer :quality, null: false, default: 1     # 0 — помогает, 1 — нейтрально, 2 — усугубляет
      t.text :feedback

      t.timestamps
    end

    # ---------- Пользовательские данные: прохождения игр ----------
    create_table :playthroughs do |t|
      t.references :story, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.string :visitor_token
      t.references :current_node, null: false, foreign_key: { to_table: :story_nodes }
      t.json :stats, null: false, default: {}
      t.integer :status, null: false, default: 0 # 0 — идёт, 1 — завершено
      t.integer :steps_count, null: false, default: 0
      t.datetime :finished_at

      t.timestamps
    end
    add_index :playthroughs, :visitor_token

    create_table :playthrough_steps do |t|
      t.references :playthrough, null: false, foreign_key: true
      t.references :story_node, null: false, foreign_key: true
      t.references :story_choice, null: false, foreign_key: true
      t.json :stats_after, null: false, default: {}
      t.integer :position, null: false

      t.timestamps
    end
  end
end
