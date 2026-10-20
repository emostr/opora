# Дневник переходит на шифрование в браузере: сервер больше не видит текст записей.
class MoveDiaryToClientSideEncryption < ActiveRecord::Migration[8.1]
  def up
    # Ключ дневника, завёрнутый ключом из пароля и ключом восстановления. Развернуть его может только браузер.
    create_table :diary_keys do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :password_salt, null: false
      t.string :password_wrapped_key, null: false
      t.string :recovery_salt, null: false
      t.string :recovery_wrapped_key, null: false
      t.integer :kdf_iterations, null: false

      t.timestamps
    end

    # Искажения теперь лежат внутри зашифрованной записи
    drop_table :journal_entry_distortions

    # Проект ещё не запущен: записи, зашифрованные старым серверным способом, сконвертировать нельзя
    # (сервер не знает ключей пользователей), поэтому удаляем их.
    execute "DELETE FROM journal_entries"

    change_table :journal_entries, bulk: true do |t|
      t.remove :title, :body, :situation, :automatic_thought, :emotions, :evidence_for, :evidence_against,
               :alternative_thought, :emotion_intensity_before, :emotion_intensity_after
      t.text :payload # {"v":1,"iv":"…","ct":"…"} — шифротекст AES-256-GCM из браузера
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
