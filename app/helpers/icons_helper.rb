# Нейтральные линейные иконки (24×24, обводка currentColor) для основного интерфейса.
# Пиксельные иконки — PixelHelper#pixel_icon — используются только в играх.
module IconsHelper
  ICON_PATHS = {
    shield: [ "M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z", "M9 12l2 2 4-4" ],
    heart: [ "M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7z" ],
    chart: [ "M3 3v18h18", "M18 17V9", "M13 17V5", "M8 17v-3" ],
    game: [ "M6 12h4", "M8 10v4", "M15 13h.01", "M18 11h.01",
            "M17.32 5H6.68a4 4 0 0 0-3.98 3.59C2.6 9.42 2 14.46 2 16a3 3 0 0 0 3 3c1 0 1.5-.5 2-1l1.41-1.41A2 2 0 0 1 9.83 16h4.34a2 2 0 0 1 1.41.59L17 18c.5.5 1 1 2 1a3 3 0 0 0 3-3c0-1.55-.6-6.58-.69-7.26A4 4 0 0 0 17.32 5z" ],
    book: [ "M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2z", "M22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7z" ],
    home: [ "M3 10.5 12 3l9 7.5", "M5 9.5V21h14V9.5" ],
    phone: [ "M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72c.13.96.36 1.9.7 2.81a2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45c.91.34 1.85.57 2.81.7A2 2 0 0 1 22 16.92z" ],
    wind: [ "M17.7 7.7a2.5 2.5 0 1 1 1.8 4.3H2", "M9.6 4.6A2 2 0 1 1 11 8H2", "M12.6 19.4A2 2 0 1 0 14 16H2" ],
    leaf: [ "M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10z", "M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12" ],
    user: [ "M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8z", "M20 21a8 8 0 0 0-16 0" ],
    lock: [ "M5 11h14v10H5z", "M7 11V7a5 5 0 0 1 10 0v4" ],
    check: [ "M20 6 9 17l-5-5" ],
    back: [ "M19 12H5", "M12 19l-7-7 7-7" ],
    arrow: [ "M5 12h14", "M12 5l7 7-7 7" ],
    moon: [ "M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z" ],
    spark: [ "M12 3l1.9 5.8L20 10l-6.1 1.2L12 17l-1.9-5.8L4 10l6.1-1.2z" ],
    plus: [ "M12 5v14", "M5 12h14" ],
    lamp: [ "M8 2h8l4 10H4z", "M12 12v6", "M8 22v-1a3 3 0 0 1 3-3h2a3 3 0 0 1 3 3v1z" ],
    clock: [ "M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z", "M12 6v6l4 2" ],
    list: [ "M8 6h13", "M8 12h13", "M8 18h13", "M3 6h.01", "M3 12h.01", "M3 18h.01" ]
  }.freeze

  def icon(name, **options)
    paths = ICON_PATHS.fetch(name.to_sym).map { |d| tag.path(d: d) }
    tag.svg(safe_join(paths), viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 2,
            "stroke-linecap": "round", "stroke-linejoin": "round", aria: { hidden: true }, focusable: false,
            class: options[:class])
  end

  def progress_bar(value, max, tone: "primary", label: nil)
    percent = max.to_i.zero? ? 0 : (value.to_f / max * 100).clamp(0, 100).round(1)
    tag.div(class: [ "progress", "tone-#{tone}" ], role: "progressbar", aria: { label: label, valuenow: value, valuemin: 0, valuemax: max }) do
      tag.span(style: "width: #{percent}%")
    end
  end
end
