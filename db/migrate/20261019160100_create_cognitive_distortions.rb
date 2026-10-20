class CreateCognitiveDistortions < ActiveRecord::Migration[8.1]
  def change
    # Справочник когнитивных искажений КПТ. Общий для игры «Интерн» и дневника.
    create_table :cognitive_distortions do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.text :description, null: false
      t.text :example
      t.text :challenge_question
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :cognitive_distortions, :key, unique: true
  end
end
