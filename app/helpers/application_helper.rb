module ApplicationHelper
  def page_title(title)
    content_for(:title) { "#{title} · Опора" }
    title
  end

  def nav_link(label, path, icon:, active: current_page?(path))
    link_to path, class: [ "flex items-center gap-2 px-2 py-2 lg:px-3 rounded-lg text-sm font-semibold no-underline hover:bg-paper",
                           (active ? "text-primary bg-primary-soft" : "text-muted") ], aria: { current: (active ? "page" : nil) } do
      icon(icon, class: "size-4") + tag.span(label)
    end
  end

  def tab_link(label, path, icon:, active: current_page?(path))
    link_to path, class: [ "flex flex-col items-center gap-1 py-2 text-[11px] font-semibold no-underline", active ? "text-primary" : "text-muted" ],
                  aria: { current: (active ? "page" : nil) } do
      icon(icon, class: "size-5") + tag.span(label)
    end
  end

  def flash_tone(type)
    type.to_s == "alert" ? "bg-alert-soft" : "bg-sage-soft"
  end

  def plural_ru(count, one, few, many)
    n = count.abs % 100
    word = if n.between?(11, 14) then many
    else
      case n % 10
      when 1 then one
      when 2..4 then few
      else many
      end
    end
    "#{count} #{word}"
  end

  def minutes_label(count) = plural_ru(count, "минута", "минуты", "минут")
  def questions_label(count) = plural_ru(count, "вопрос", "вопроса", "вопросов")

  def assessment_change_class(assessment, delta)
    return if assessment.descriptive? || delta.zero?

    delta.positive? == assessment.higher_is_better? ? "bg-sage-soft" : "bg-alert-soft"
  end

  def assessment_trend_label(assessment, delta)
    return "Без изменений" if delta.zero?
    return format("%+d", delta) if assessment.descriptive?
    return "Лучше на #{delta.abs}" if delta.positive? == assessment.higher_is_better?

    delta.positive? ? "Выше на #{delta}" : "Ниже на #{delta.abs}"
  end

  def assessment_scale_tone(assessment, scale)
    return scale.score_band.tone if scale.score_band
    return "dusk" if assessment.descriptive?
    return "high" if scale.percent >= 60
    return "moderate" if scale.percent >= 35

    "calm"
  end
end
