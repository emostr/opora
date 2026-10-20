class CreateCrisisLines < ActiveRecord::Migration[8.1]
  def change
    create_table :crisis_lines do |t|
      t.string :name, null: false
      t.string :phone, null: false
      t.text :description
      t.string :hours
      t.string :region
      t.string :url
      t.boolean :free_of_charge, null: false, default: true
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true

      t.timestamps
    end
  end
end
