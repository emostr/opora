class CreateUsersAndSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      # Шифруется детерминированно (ActiveRecord::Encryption) — поиск при входе работает,
      # но в файле БД адрес не читается.
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.string :display_name
      t.string :time_zone, null: false, default: "Europe/Moscow"

      t.timestamps
    end
    add_index :users, :email_address, unique: true

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent

      t.timestamps
    end
  end
end
