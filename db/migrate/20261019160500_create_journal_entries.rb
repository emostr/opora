class CreateJournalEntries < ActiveRecord::Migration[8.1]
  def change
    # Все текстовые поля шифруются ActiveRecord::Encryption (недетерминированно, AES-256-GCM).
    # Тип text — шифротекст длиннее исходного текста.
    create_table :journal_entries do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :kind, null: false, default: 0 # 0 — свободная запись, 1 — КПТ-дневник мыслей
      t.date :entry_on, null: false
      t.integer :mood                    # 1..10, открыто — для графика настроения
      t.text :title
      t.text :body
      t.text :situation
      t.text :automatic_thought
      t.text :emotions
      t.integer :emotion_intensity_before # 0..100
      t.text :evidence_for
      t.text :evidence_against
      t.text :alternative_thought
      t.integer :emotion_intensity_after  # 0..100

      t.timestamps
    end
    add_index :journal_entries, [ :user_id, :entry_on ]

    create_table :journal_entry_distortions do |t|
      t.references :journal_entry, null: false, foreign_key: true
      t.references :cognitive_distortion, null: false, foreign_key: true

      t.timestamps
    end
    add_index :journal_entry_distortions, [ :journal_entry_id, :cognitive_distortion_id ], unique: true, name: "index_journal_entry_distortions_uniqueness"
  end
end
