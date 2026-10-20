# Динамика результатов по месяцам: среднее за месяц для общего балла и каждой субшкалы.
class MonthlyProgress
  Series = Struct.new(:key, :title, :max, :values, keyword_init: true)

  attr_reader :months

  def initialize(assessment, attempts)
    @assessment = assessment
    @attempts = attempts.to_a
    @by_month = @attempts.group_by { |a| a.completed_at.beginning_of_month.to_date }
    @months = @by_month.keys.sort
  end

  def any? = @attempts.any?
  def enough_for_chart? = @months.size >= 2 || @attempts.size >= 2

  def labels
    @months.map { |m| I18n.l(m, format: "%b %Y") }
  end

  def series
    list = []
    unless @assessment.scored_by_subscales?
      list << Series.new(key: "total", title: "Общий балл", max: @attempts.last.max_score,
                         values: @months.map { |m| average(@by_month[m].map(&:total_score)) })
    end
    @assessment.subscales.each do |subscale|
      values = @months.map do |m|
        average(@by_month[m].flat_map(&:scale_scores).select { |s| s.assessment_subscale_id == subscale.id }.map(&:score))
      end
      max = @attempts.last.scale_scores.find { |s| s.assessment_subscale_id == subscale.id }&.max_score
      list << Series.new(key: subscale.key, title: subscale.title, max: max, values: values)
    end
    list
  end

  def trend
    first, last = @attempts.first, @attempts.last
    return if first == last

    last.total_score - first.total_score
  end

  private
    def average(values)
      values.compact.presence && (values.sum.to_f / values.compact.size).round(1)
    end
end
