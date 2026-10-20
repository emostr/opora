# Лёгкие SVG-графики без JS-библиотек: рендерятся на сервере и весят пару килобайт.
module ChartsHelper
  CHART_W = 480
  CHART_H = 220
  PAD = { left: 34, right: 12, top: 14, bottom: 34 }.freeze
  SERIES_TONES = %w[primary lamp sage dusk].freeze

  # series: [{ title:, values: [Float|nil], tone: }]
  def line_chart(labels:, series:, max:, min: 0, aria_label:)
    plot_w = CHART_W - PAD[:left] - PAD[:right]
    plot_h = CHART_H - PAD[:top] - PAD[:bottom]
    step = labels.size > 1 ? plot_w.to_f / (labels.size - 1) : 0
    x_at = ->(i) { PAD[:left] + (labels.size > 1 ? i * step : plot_w / 2.0) }
    y_at = ->(v) { PAD[:top] + plot_h - ((v - min) / (max - min).to_f * plot_h) }

    grid = 5.times.map do |i|
      value = min + (max - min) * i / 4.0
      y = y_at.(value).round(1)
      tag.line(x1: PAD[:left], x2: CHART_W - PAD[:right], y1: y, y2: y, class: "stroke-edge", "stroke-width": 1) +
        tag.text(value.round.to_s, x: PAD[:left] - 6, y: y + 4, "text-anchor": "end", class: "fill-muted", "font-size": 11)
    end

    every = (labels.size / 6.0).ceil.clamp(1, 100)
    x_labels = labels.each_with_index.map do |label, i|
      next unless (i % every).zero? || i == labels.size - 1

      tag.text(label, x: x_at.(i).round(1), y: CHART_H - 12, "text-anchor": "middle", class: "fill-muted", "font-size": 11)
    end

    lines = series.each_with_index.map do |s, si|
      tone = s[:tone] || SERIES_TONES[si % SERIES_TONES.size]
      points = s[:values].each_with_index.filter_map { |v, i| [ x_at.(i).round(1), y_at.(v).round(1) ] if v }
      next if points.empty?

      path = tag.polyline(points: points.map { |p| p.join(",") }.join(" "), fill: "none", stroke: "currentColor",
                          "stroke-width": 2.5, "stroke-linejoin": "round", "stroke-linecap": "round")
      dots = points.map { |x, y| tag.circle(cx: x, cy: y, r: 4.5, fill: "currentColor", class: "stroke-card", "stroke-width": 2) }
      tag.g(path + safe_join(dots), class: "tone-#{tone}")
    end

    tag.svg(viewBox: "0 0 #{CHART_W} #{CHART_H}", class: "w-full h-auto", role: "img", aria: { label: aria_label }) do
      safe_join(grid) + safe_join(x_labels.compact) + safe_join(lines.compact)
    end
  end

  def chart_legend(series)
    tag.ul(class: "flex flex-wrap gap-x-4 gap-y-1 text-sm") do
      safe_join(series.each_with_index.map do |s, si|
        tone = s[:tone] || SERIES_TONES[si % SERIES_TONES.size]
        tag.li(class: "flex items-center gap-2") do
          tag.span(class: "inline-block size-2.5 rounded-full tone-#{tone} bg-current") + s[:title]
        end
      end)
    end
  end

  # Полоса диапазонов интерпретации с отметкой текущего балла
  def band_strip(bands, score, max)
    return "".html_safe if bands.empty?

    marker = (score.to_f / max * 100).clamp(0, 100).round(1)
    tag.div(class: "relative pt-4") do
      tag.div(class: "absolute top-0 -translate-x-1/2 text-ink", style: "left: #{marker}%", aria: { hidden: true }) do
        tag.svg(tag.path(d: "M0 0h10L5 6z", fill: "currentColor"), viewBox: "0 0 10 6", class: "w-3 h-auto")
      end +
        tag.div(class: "flex h-2.5 gap-1") do
          safe_join(bands.map do |band|
            width = ((band.max_score - band.min_score + 1).to_f / (max + 1) * 100).round(2)
            tag.div(class: "tone-#{band.tone} bg-current rounded-full opacity-80", style: "width: #{width}%", title: band.label)
          end)
        end
    end
  end
end
