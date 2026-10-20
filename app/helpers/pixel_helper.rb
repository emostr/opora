# Пиксельные иконки и элементы игрового интерфейса.
module PixelHelper
  ICONS = {
    heart: %w[.xx.xx.. xxxxxxx. xxxxxxx. xxxxxxx. .xxxxx.. ..xxx... ...x.... ........],
    chart: %w[........ ......x. ......x. ...x..x. ...x..x. x..x..x. x..x..x. xxxxxxxx],
    game: %w[........ .xxxxxx. xx.xxxxx x...x.xx xx.xxxxx xxxxx.xx xx....xx ........],
    book: %w[xxx..xxx x.xxxx.x x..xx..x x..xx..x x..xx..x x..xx..x xxxxxxxx ...xx...],
    lamp: %w[..xxxx.. .xxxxxx. xxxxxxxx ...xx... ...xx... ...xx... .xxxxxx. ........],
    phone: %w[.xx..... xxx..... xx...... xx...... .xx..xx. ..xxxxx. ...xxx.. ........],
    wind: %w[....xx.. .....x.. xxxxxx.. ........ xxxxxxxx ......x. .....xx. ........],
    leaf: %w[....xxxx ..xxxxxx .xxxxx.x .xxxx.xx .xxx.xxx ..x.xxx. .x...... x.......],
    user: %w[..xxxx.. ..xxxx.. ..xxxx.. ........ .xxxxxx. xxxxxxxx xxxxxxxx ........],
    lock: %w[..xxxx.. .x....x. .x....x. xxxxxxxx xxx..xxx xxx..xxx xxxxxxxx ........],
    check: %w[........ .......x ......xx x....xx. xx..xx.. .xxxx... ..xx.... ........],
    back: %w[........ ..x..... .xx..... xxxxxxxx .xx..... ..x..... ........ ........],
    moon: %w[..xxx... .xx..... xx...... xx...... xx...... .xx...x. ..xxxx.. ........],
    sun: %w[x..x..x. .x.x.x.. ..xxx... xxxxxxx. ..xxx... .x.x.x.. x..x..x. ........],
    spark: %w[...x.... ...x.... ..xxx... xxxxxxx. ..xxx... ...x.... ...x.... ........],
    plus: %w[........ ...xx... ...xx... .xxxxxx. .xxxxxx. ...xx... ...xx... ........]
  }.freeze

  def pixel_icon(name, **options)
    rows = ICONS.fetch(name.to_sym)
    d = +""
    rows.each_with_index do |row, y|
      row.scan(/x+/) { d << "M#{Regexp.last_match.begin(0)} #{y}.5h#{Regexp.last_match[0].size}" }
    end
    tag.svg(tag.path(d: d, stroke: "currentColor"), viewBox: "0 0 8 8", "shape-rendering": "crispEdges",
            aria: { hidden: true }, focusable: false, class: options[:class])
  end

  # Сегментированная полоса: счётчик заполнения из 10–20 «пикселей»
  def pixel_bar(value, max, tone:, segments: nil, label: nil)
    segments ||= max.to_i.clamp(1, 20)
    filled = max.to_i.zero? ? 0 : (value.to_f / max * segments).round
    tag.div(class: [ "pixel-bar", "tone-#{tone}" ], style: "grid-template-columns: repeat(#{segments}, 1fr)",
            role: "meter", aria: { label: label, valuenow: value, valuemin: 0, valuemax: max }) do
      safe_join(Array.new(segments) { |i| tag.span(data: (i < filled ? { on: true } : nil)) })
    end
  end

  def stat_tone(stat, value)
    return "alert" if stat.critical?(value)

    stat.color
  end

  def scene_image(path, alt: "", **options)
    return "".html_safe if path.blank?

    image_tag(path, alt: alt, class: [ "w-full h-auto block pixelated", options[:class] ], width: 640, height: 360, decoding: "async")
  end

  # Сцена для мини-игры заземления: полки с предметами, зелёные нужно найти.
  GROUNDING_OBJECTS = [
    { name: "кактус", green: true, x: 6, y: 5, rows: %w[..g.. .ggg. gGgGg .ggg. .ggg. wwwww .www.], legend: { "g" => :green, "G" => :green_hi, "w" => :wood_hi } },
    { name: "красное яблоко", green: false, x: 18, y: 7, rows: %w[..b.. .rrr. rrrrr rrrrr .rrr.], legend: { "r" => :red, "b" => :wood_dk } },
    { name: "синяя книга", green: false, x: 28, y: 4, rows: %w[bbb bwb bbb bbb bwb bbb bbb bbb], legend: { "b" => :blue, "w" => :blue_lt } },
    { name: "зелёная кружка", green: true, x: 38, y: 7, rows: %w[gggg. ggggg ggg.g ggggg gggg.], legend: { "g" => :green_dk } },
    { name: "жёлтая уточка", green: false, x: 50, y: 7, rows: %w[.yy.. yyyo. .yyyy yyyyy], legend: { "y" => :yellow, "o" => :orange } },
    { name: "фиолетовый мяч", green: false, x: 8, y: 18, rows: %w[.pp. pppp pppp .pp.], legend: { "p" => :purple } },
    { name: "зелёная книга", green: true, x: 22, y: 15, rows: %w[ggg gwg ggg ggg gwg ggg ggg], legend: { "g" => :green, "w" => :green_hi } },
    { name: "оранжевый апельсин", green: false, x: 34, y: 18, rows: %w[..g. .oo. oooo .oo.], legend: { "o" => :orange, "g" => :green_dk } },
    { name: "зелёный лягушонок", green: true, x: 48, y: 17, rows: %w[g...g ggggg gwgwg ggggg .g.g.], legend: { "g" => :green, "w" => :white } },
    { name: "розовая подушка", green: false, x: 14, y: 28, rows: %w[pppppp pppppp pppppp], legend: { "p" => :pink } },
    { name: "серый ключ", green: false, x: 40, y: 29, rows: %w[mm.... mmmmmm mm..m.], legend: { "m" => :grey } }
  ].freeze

  def grounding_scene_svg
    bg = PixelArt::Canvas.new(64, 36, :cream)
    bg.rect(0, 33, 64, 3, :wood)
    [ 12, 24 ].each { |y| bg.rect(2, y, 60, 2, :wood_hi) ; bg.hline(2, y + 2, 60, :wood_dk) }
    bg.rect(0, 31, 64, 2, :wood_dk)
    objects = GROUNDING_OBJECTS.map do |object|
      canvas = PixelArt::Canvas.new(object[:rows].first.size, object[:rows].size)
      canvas.sprite(0, 0, object[:rows], object[:legend])
      w, h = canvas.width, canvas.height
      tag.g(class: "cursor-pointer outline-none [&:focus-visible>rect]:stroke-lamp",
            transform: "translate(#{object[:x]} #{object[:y]})", tabindex: 0, role: "button",
            aria: { label: object[:name] },
            data: { action: "click->grounding#pick keydown.enter->grounding#pick keydown.space->grounding#pick",
                    grounding_green_param: object[:green], grounding_target: "object" }) do
        tag.rect(x: -1.5, y: -1.5, width: w + 3, height: h + 3, fill: "transparent", stroke: "transparent",
                 "stroke-width": 0.6, rx: 1) + canvas.to_svg_inner.html_safe
      end
    end
    tag.svg(viewBox: "0 0 64 36", "shape-rendering": "crispEdges", class: "w-full h-auto block select-none",
            role: "group", aria: { label: "Полки с предметами разных цветов" }) do
      bg.to_svg_inner.html_safe + safe_join(objects)
    end
  end
end
