class StoryStat < ApplicationRecord
  belongs_to :story

  enum :polarity, { higher_is_better: 0, higher_is_worse: 1 }

  validates :key, :label, presence: true

  def percent(value)
    ((value.to_i - min_value) * 100.0 / (max_value - min_value)).round
  end

  # Насколько состояние «тревожное» с точки зрения шкалы — для подсветки полосы.
  def critical?(value)
    higher_is_worse? ? percent(value) >= 80 : percent(value) <= 20
  end
end
