class AddAssessmentPresentation < ActiveRecord::Migration[8.1]
  def change
    add_column :assessments, :score_direction, :string, default: "lower_is_better", null: false
    add_column :assessments, :form_url, :string
  end
end
