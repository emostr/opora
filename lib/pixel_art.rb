# Крошечный генератор пиксель-арта: рисуем на сетке, выгружаем в SVG.
# Соседние пиксели одного цвета склеиваются в полосы, поэтому сцена весит считанные килобайты.
#   bin/rails pixel_art:build — пересобрать app/assets/images/scenes/*.svg
module PixelArt
  PALETTE = {
    ink: "#15131f", night: "#1d1b33", deep: "#2b2545", dusk: "#3a3157", wall: "#4a3f6b", wall_lit: "#5d4f80",
    glow: "#7a6690", lamp: "#f6c56b", lamp_hi: "#ffe7a3", cream: "#f3e6c8", paper: "#fbf3e4",
    wood: "#8a5a3c", wood_dk: "#5e3b28", wood_hi: "#a8724c",
    green: "#6fae5f", green_dk: "#3f7a46", green_hi: "#9bd17f",
    skin: "#f0c6a0", skin_dk: "#c99572", hair: "#4a2e24", hair_lt: "#b5713d",
    red: "#d9574a", red_dk: "#9c3a32", pink: "#e9a1a8", orange: "#ef9a4b",
    blue: "#4f7cc2", blue_dk: "#34558f", blue_lt: "#9cc3e8", sky: "#a8d4f0", sky_hi: "#d6ecf7",
    grey: "#8c8aa8", grey_dk: "#5f5d7a", metal: "#b9b7cc", white: "#ffffff", yellow: "#f2d14b",
    dawn: "#f4b49a", dawn_hi: "#fbd9b0", purple: "#8e6bb8"
  }.freeze

  class Canvas
    attr_reader :width, :height

    def initialize(width, height, background = nil)
      @width = width
      @height = height
      @pixels = Array.new(height) { Array.new(width) }
      rect(0, 0, width, height, background) if background
    end

    def px(x, y, color)
      return if x.negative? || y.negative? || x >= width || y >= height

      @pixels[y][x] = color && PALETTE.fetch(color)
    end

    def rect(x, y, w, h, color)
      h.times { |dy| w.times { |dx| px(x + dx, y + dy, color) } }
    end

    def hline(x, y, length, color) = rect(x, y, length, 1, color)
    def vline(x, y, length, color) = rect(x, y, 1, length, color)

    def frame(x, y, w, h, color)
      hline(x, y, w, color)
      hline(x, y + h - 1, w, color)
      vline(x, y, h, color)
      vline(x + w - 1, y, h, color)
    end

    # Шахматный дизеринг поверх существующих пикселей — для света и теней
    def dither(x, y, w, h, color, phase = 0)
      h.times { |dy| w.times { |dx| px(x + dx, y + dy, color) if (x + dx + y + dy + phase).even? } }
    end

    def disc(cx, cy, r, color)
      (-r..r).each { |dy| (-r..r).each { |dx| px(cx + dx, cy + dy, color) if dx * dx + dy * dy <= r * r + r * 0.6 } }
    end

    # ASCII-спрайт: каждый символ — ключ палитры из legend, «.» — прозрачность
    def sprite(x, y, rows, legend)
      rows.each_with_index do |row, dy|
        row.each_char.with_index { |ch, dx| px(x + dx, y + dy, legend.fetch(ch)) unless ch == "." }
      end
    end

    # Один <path> на цвет: каждая горизонтальная полоса — «M x y.5 h длина» с обводкой толщиной в пиксель.
    def to_svg_inner
      runs = Hash.new { |h, k| h[k] = +"" }
      @pixels.each_with_index do |row, y|
        x = 0
        while x < width
          color = row[x]
          run = 1
          run += 1 while x + run < width && row[x + run] == color
          runs[color] << "M#{x} #{y}.5h#{run}" if color
          x += run
        end
      end
      runs.map { |color, d| %(<path stroke="#{color}" d="#{d}"/>) }.join
    end

    def to_svg(title: nil)
      label = title ? %( role="img" aria-label="#{title}") : %( aria-hidden="true")
      %(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{width} #{height}" shape-rendering="crispEdges"#{label}>) +
        (title ? "<title>#{title}</title>" : "") + to_svg_inner + "</svg>\n"
    end
  end

  module Sprites
    PERSON = [
      ".hhh.",
      "hsssh",
      ".sss.",
      "ccccc",
      "ccccc",
      "ccccc",
      ".ccc.",
      ".l.l.",
      ".l.l."
    ].freeze

    CAT = [
      "k...k.",
      "kkkkk.",
      "kykyk.",
      "kkkkk..k",
      ".kkkkkkk",
      ".kkkkkk.",
      ".k.k.k.."
    ].freeze

    PLANT = [
      ".g.g.",
      "gGgGg",
      ".gGg.",
      "g.G.g",
      "..G..",
      ".www.",
      ".www.",
      "..w.."
    ].freeze

    def self.person(canvas, x, y, shirt:, hair: :hair, legs: :deep)
      canvas.sprite(x, y, PERSON, "h" => hair, "s" => :skin, "c" => shirt, "l" => legs)
    end
  end

  module Scenes
    module_function

    def all
      {
        "room_night" => [ "Уютная комната ночью: лампа, кот на кровати, звёзды за окном", room(:night) ],
        "room_dawn" => [ "Та же комната на рассвете", room(:dawn) ],
        "metro" => [ "Переполненный вагон метро в тоннеле", metro ],
        "platform" => [ "Платформа метро со скамейкой", platform ],
        "park" => [ "Солнечный парк со скамейкой и деревьями", park ],
        "desk_day" => [ "Рабочий стол днём: ноутбук с десятками вкладок, стикеры", desk(:day) ],
        "desk_night" => [ "Рабочий стол поздним вечером при свете лампы", desk(:night) ],
        "therapy_room" => [ "Кабинет психотерапевта: два кресла, растение, книжная полка", therapy_room ],
        "therapy_mikhail" => [ "Кабинет психотерапевта, в кресле пациент в сером свитере", therapy_room(shirt: :grey_dk, hair: :ink) ],
        "therapy_katya" => [ "Кабинет психотерапевта, в кресле пациентка в голубой кофте", therapy_room(shirt: :blue_lt, hair: :ink) ],
        "therapy_lena" => [ "Кабинет психотерапевта, в кресле пациентка в зелёном", therapy_room(shirt: :green, hair: :hair) ],
        "hero" => [ "Пиксельная лампа на подоконнике и кружка чая", hero ],
        "kitchen" => [ "Утренняя кухня: солнце в окне, чайник, тостер", kitchen ],
        "bathroom" => [ "Ванная: раковина, зеркало, кран с водой", bathroom ],
        "party" => [ "Вечеринка: гирлянды, шарики, гости", party ],
        "bed_night" => [ "Ночь, кровать, часы показывают 3:00, светится телефон", bed_night ],
        "doorway" => [ "Дверь подъезда с ручкой, человек с пакетом из магазина", doorway ]
      }
    end

    def room(time)
      night = time == :night
      c = Canvas.new(64, 36, night ? :dusk : :wall_lit)
      # пол
      c.rect(0, 28, 64, 8, :wood_dk)
      [ 30, 33 ].each { |y| c.hline(0, y, 64, :wood) }
      c.rect(14, 30, 26, 5, night ? :purple : :pink)
      c.dither(14, 30, 26, 5, night ? :wall : :dawn)
      # окно
      c.rect(5, 4, 16, 13, :cream)
      c.rect(6, 5, 14, 11, night ? :night : :dawn)
      if night
        [ [ 8, 7 ], [ 15, 6 ], [ 11, 10 ], [ 17, 12 ], [ 9, 13 ] ].each { |x, y| c.px(x, y, :lamp_hi) }
        c.disc(16, 8, 1, :cream)
      else
        c.rect(6, 11, 14, 5, :dawn_hi)
        c.disc(13, 12, 2, :lamp_hi)
        c.hline(6, 14, 14, :orange)
      end
      c.vline(12, 5, 11, :cream)
      c.hline(6, 10, 14, :cream)
      c.rect(4, 17, 18, 1, :wood_hi)
      c.sprite(6, 9, Sprites::PLANT, "g" => :green, "G" => :green_dk, "w" => :red_dk)
      # лампа и свет
      if night
        c.dither(22, 6, 16, 22, :glow)
        c.dither(25, 9, 10, 16, :wall_lit, 1)
      end
      c.rect(27, 22, 6, 6, :wood)
      c.rect(29, 15, 2, 7, :grey_dk)
      c.rect(26, 11, 8, 4, night ? :lamp : :cream)
      c.hline(27, 10, 6, night ? :lamp_hi : :cream)
      # кровать
      c.rect(36, 20, 26, 6, :blue)
      c.dither(36, 20, 26, 6, :blue_dk)
      c.rect(36, 18, 6, 3, :cream)
      c.rect(34, 16, 2, 12, :wood)
      c.rect(62, 19, 2, 9, :wood)
      c.rect(36, 26, 26, 2, :wood_dk)
      # кот
      c.sprite(50, 13, Sprites::CAT, "k" => :lamp, "y" => :green_dk)
      # картинка на стене
      c.frame(44, 5, 10, 7, :wood_hi)
      c.rect(45, 6, 8, 5, :sky)
      c.rect(45, 9, 8, 2, :green)
      c.px(50, 7, :lamp_hi)
      c
    end

    def metro
      c = Canvas.new(64, 36, :metal)
      # потолок и лампы
      c.rect(0, 0, 64, 4, :grey)
      [ 4, 24, 44 ].each { |x| c.rect(x, 1, 14, 2, :lamp_hi) }
      # окна в тоннель
      [ 2, 34 ].each do |x|
        c.rect(x, 7, 28, 10, :grey_dk)
        c.rect(x + 1, 8, 26, 8, :ink)
        c.hline(x + 3, 11, 9, :deep)
        c.hline(x + 14, 13, 7, :deep)
      end
      # поручень
      c.hline(0, 5, 64, :yellow)
      [ 16, 32, 48 ].each { |x| c.vline(x, 5, 26, :yellow) }
      # сиденья
      c.rect(0, 24, 64, 4, :blue_dk)
      c.rect(0, 22, 64, 2, :blue)
      c.rect(0, 28, 64, 8, :grey_dk)
      c.dither(0, 30, 64, 6, :grey)
      # пассажиры
      [ [ 3, :red, :hair ], [ 9, :green_dk, :hair_lt ], [ 20, :purple, :ink ], [ 26, :orange, :hair ],
        [ 37, :blue_lt, :hair_lt ], [ 43, :wood, :ink ], [ 53, :pink, :hair ] ].each do |x, shirt, hair|
        Sprites.person(c, x, 17, shirt: shirt, hair: hair)
      end
      # главный герой — в центре, крупнее не нужно: выделим жёлтым шарфом
      Sprites.person(c, 29, 18, shirt: :lamp, hair: :hair_lt)
      c.hline(29, 21, 5, :red)
      c
    end

    def platform
      c = Canvas.new(64, 36, :cream)
      # плитка
      (0...64).step(4) { |x| c.vline(x, 0, 22, :metal) }
      (0...22).step(4) { |y| c.hline(0, y, 64, :metal) }
      c.rect(0, 9, 64, 3, :blue)
      # знак метро
      c.rect(28, 2, 8, 6, :red)
      c.sprite(29, 3, [ "w....w", "ww..ww", "w.ww.w", "w....w" ], "w" => :white)
      # поезд справа
      c.rect(44, 12, 20, 14, :blue_dk)
      c.rect(46, 14, 6, 5, :sky_hi)
      c.rect(55, 14, 6, 5, :sky_hi)
      c.hline(44, 21, 20, :lamp)
      # пол
      c.rect(0, 26, 64, 10, :grey)
      c.hline(0, 26, 64, :yellow)
      c.dither(0, 28, 64, 8, :metal)
      # скамейка
      c.rect(6, 20, 22, 2, :wood)
      c.rect(6, 17, 22, 2, :wood_hi)
      c.rect(8, 22, 2, 5, :grey_dk)
      c.rect(24, 22, 2, 5, :grey_dk)
      Sprites.person(c, 13, 13, shirt: :lamp, hair: :hair_lt)
      c.rect(13, 20, 5, 2, :lamp)
      # фонарь
      c.vline(36, 4, 22, :grey_dk)
      c.rect(34, 3, 5, 2, :lamp_hi)
      c
    end

    def park
      c = Canvas.new(64, 36, :sky)
      c.rect(0, 0, 64, 8, :sky_hi)
      c.disc(54, 6, 3, :lamp_hi)
      c.dither(48, 1, 13, 11, :sky_hi)
      # облака
      c.rect(8, 5, 10, 2, :white)
      c.rect(10, 4, 5, 1, :white)
      c.rect(28, 8, 8, 2, :white)
      # холмы и трава
      c.rect(0, 20, 64, 16, :green)
      c.rect(0, 18, 24, 2, :green)
      c.dither(0, 26, 64, 10, :green_hi)
      # дорожка
      (26..35).each { |y| c.hline(28 - (y - 26), y, 10 + (y - 26) * 2, :cream) }
      # деревья
      [ [ 6, 6 ], [ 46, 9 ] ].each do |x, y|
        c.rect(x + 4, y + 9, 3, 8, :wood_dk)
        c.disc(x + 5, y + 5, 5, :green_dk)
        c.disc(x + 3, y + 7, 3, :green)
        c.dither(x + 2, y + 2, 8, 6, :green)
      end
      # скамейка
      c.rect(14, 24, 14, 2, :wood)
      c.rect(14, 21, 14, 2, :wood_hi)
      c.vline(15, 26, 3, :wood_dk)
      c.vline(26, 26, 3, :wood_dk)
      Sprites.person(c, 18, 16, shirt: :lamp, hair: :hair_lt)
      c.rect(18, 23, 5, 1, :lamp)
      # цветы
      [ [ 4, 30, :red ], [ 9, 33, :yellow ], [ 52, 31, :pink ], [ 58, 28, :yellow ], [ 40, 33, :red ] ].each do |x, y, col|
        c.px(x, y, col)
        c.px(x, y + 1, :green_dk)
      end
      c
    end

    def desk(time)
      day = time == :day
      c = Canvas.new(64, 36, day ? :cream : :deep)
      # окно
      c.rect(40, 3, 20, 14, day ? :white : :grey_dk)
      c.rect(41, 4, 18, 12, day ? :sky : :night)
      if day
        c.rect(41, 12, 18, 4, :green)
        c.disc(55, 7, 2, :lamp_hi)
      else
        [ [ 44, 6 ], [ 52, 9 ], [ 48, 13 ] ].each { |x, y| c.px(x, y, :lamp_hi) }
      end
      c.vline(50, 4, 12, day ? :white : :grey_dk)
      # часы
      c.disc(28, 7, 4, :white)
      c.frame(24, 3, 9, 9, :grey_dk)
      c.vline(28, 4, 4, :ink)
      c.hline(28, 7, 3, :red)
      # стикеры
      [ [ 4, 4, :yellow ], [ 9, 6, :pink ], [ 5, 10, :green_hi ], [ 13, 3, :blue_lt ], [ 15, 9, :yellow ], [ 10, 14, :orange ] ].each do |x, y, col|
        c.rect(x, y, 4, 4, col)
        c.hline(x + 1, y + 1, 2, :grey_dk)
      end
      # лампа ночью
      unless day
        c.dither(2, 12, 30, 16, :dusk)
        c.rect(4, 14, 2, 10, :grey_dk)
        c.rect(3, 12, 7, 3, :lamp)
      end
      # стол
      c.rect(0, 25, 64, 3, :wood_hi)
      c.rect(0, 28, 64, 8, :wood)
      c.dither(0, 30, 64, 6, :wood_dk)
      # ноутбук с вкладками
      c.rect(14, 12, 24, 13, :grey_dk)
      c.rect(15, 13, 22, 11, day ? :white : :blue_lt)
      cols = %i[red blue green yellow purple orange pink blue_dk red green_dk yellow]
      cols.each_with_index { |col, i| c.rect(15 + i * 2, 13, 2, 1, col) }
      [ 16, 18, 20 ].each { |y| c.hline(17, y, 14 - (y % 3) * 3, :grey) }
      c.rect(12, 25, 28, 1, :metal)
      # кружка и бумаги
      c.rect(44, 20, 5, 5, :red)
      c.vline(49, 21, 2, :red)
      c.px(46, 18, :metal)
      c.px(45, 17, :metal)
      c.rect(52, 22, 9, 3, :paper)
      c.rect(53, 21, 8, 1, :paper)
      c.hline(54, 23, 5, :grey)
      c
    end

    def therapy_room(shirt: :purple, hair: :hair_lt)
      c = Canvas.new(64, 36, :wall_lit)
      c.dither(0, 0, 64, 26, :wall)
      # окно
      c.rect(25, 3, 14, 12, :cream)
      c.rect(26, 4, 12, 10, :sky)
      c.rect(26, 10, 12, 4, :green)
      c.vline(31, 4, 10, :cream)
      # книжная полка
      c.rect(2, 4, 14, 20, :wood_dk)
      [ 9, 16 ].each { |y| c.hline(3, y, 12, :wood) }
      x = 3
      %i[red blue lamp green purple orange blue_lt red_dk].each_with_index do |col, i|
        h = 4 + (i % 3)
        c.rect(x, 9 - h, 1 + (i % 2), h, col)
        c.rect(x + 1, 17 - h, 1, h - 1, col)
        x += 2 + (i % 2)
        break if x > 14
      end
      # часы
      c.disc(50, 7, 3, :white)
      c.vline(50, 5, 2, :ink)
      c.hline(50, 7, 2, :ink)
      # пол и ковёр
      c.rect(0, 26, 64, 10, :wood)
      c.dither(0, 28, 64, 8, :wood_dk)
      c.rect(14, 29, 36, 5, :dawn)
      c.dither(14, 29, 36, 5, :orange)
      # кресла
      [ [ 8, :blue ], [ 42, :green_dk ] ].each do |ax, col|
        c.rect(ax, 18, 14, 9, col)
        c.rect(ax + 2, 14, 10, 5, col)
        c.rect(ax - 1, 19, 2, 8, col)
        c.rect(ax + 13, 19, 2, 8, col)
        c.vline(ax + 1, 27, 2, :wood_dk)
        c.vline(ax + 12, 27, 2, :wood_dk)
      end
      Sprites.person(c, 12, 10, shirt: :lamp, hair: :hair)
      Sprites.person(c, 47, 10, shirt: shirt, hair: hair)
      # столик с салфетками и растением
      c.rect(28, 22, 8, 2, :wood_hi)
      c.vline(31, 24, 4, :wood_dk)
      c.rect(29, 20, 3, 2, :white)
      c.sprite(55, 18, Sprites::PLANT, "g" => :green, "G" => :green_dk, "w" => :wood_hi)
      c
    end

    # Цифры 3×5 для часов
    DIGITS = {
      "0" => %w[xxx x.x x.x x.x xxx], "1" => %w[.x. xx. .x. .x. xxx], "2" => %w[xxx ..x xxx x.. xxx],
      "3" => %w[xxx ..x xxx ..x xxx], ":" => %w[... .x. ... .x. ...]
    }.freeze

    def text(c, x, y, string, color)
      string.each_char do |char|
        c.sprite(x, y, DIGITS.fetch(char), "x" => color)
        x += char == ":" ? 3 : 4
      end
    end

    def kitchen
      c = Canvas.new(64, 36, :cream)
      # плитка-фартук
      c.rect(15, 15, 49, 7, :white)
      (15...64).step(4) { |x| c.vline(x, 15, 7, :metal) }
      c.hline(15, 18, 49, :metal)
      # окно с солнцем
      c.rect(38, 2, 22, 13, :white)
      c.rect(39, 3, 20, 11, :sky)
      c.dither(39, 3, 20, 4, :sky_hi)
      c.disc(53, 7, 2, :lamp_hi)
      c.rect(39, 11, 20, 3, :green)
      c.vline(48, 3, 11, :white)
      c.rect(37, 14, 24, 1, :wood_hi)
      c.sprite(41, 6, Sprites::PLANT, "g" => :green, "G" => :green_dk, "w" => :red_dk)
      # солнечный луч на стене
      c.dither(26, 4, 12, 11, :dawn_hi)
      # холодильник
      c.rect(3, 5, 12, 27, :white)
      c.frame(3, 5, 12, 27, :grey)
      c.hline(3, 15, 12, :grey)
      c.vline(13, 8, 5, :grey_dk)
      c.vline(13, 18, 6, :grey_dk)
      c.rect(6, 9, 3, 3, :yellow)
      c.rect(9, 10, 2, 2, :pink)
      # столешница и шкафы
      c.rect(15, 22, 49, 2, :wood_hi)
      c.rect(15, 24, 49, 8, :wood)
      [ 15, 27, 39, 51 ].each do |x|
        c.frame(x + 1, 25, 11, 6, :wood_dk)
        c.hline(x + 5, 27, 3, :metal)
      end
      # чайник с паром и тостер
      c.rect(20, 18, 6, 4, :red)
      c.hline(21, 17, 4, :red_dk)
      c.px(26, 19, :red)
      c.px(27, 18, :red)
      [ [ 22, 15 ], [ 23, 14 ], [ 22, 13 ], [ 24, 12 ] ].each { |x, y| c.px(x, y, :metal) }
      c.rect(30, 19, 7, 3, :metal)
      c.hline(31, 18, 2, :grey_dk)
      c.hline(34, 18, 2, :grey_dk)
      c.rect(42, 20, 3, 2, :blue)
      # пол
      c.rect(0, 32, 64, 4, :wood_dk)
      c.dither(0, 33, 64, 3, :wood)
      c
    end

    def bathroom
      c = Canvas.new(64, 36, :blue_lt)
      (0...64).step(4) { |x| c.vline(x, 0, 24, :sky_hi) }
      (0...24).step(4) { |y| c.hline(0, y, 64, :sky_hi) }
      # зеркало
      c.rect(22, 3, 20, 13, :grey)
      c.rect(23, 4, 18, 11, :sky_hi)
      c.dither(23, 4, 18, 11, :white)
      c.px(37, 6, :white)
      c.px(38, 7, :white)
      # раковина
      c.rect(20, 19, 24, 4, :white)
      c.rect(22, 23, 20, 2, :metal)
      c.rect(29, 25, 6, 8, :white)
      c.frame(20, 19, 24, 4, :metal)
      # кран и струя воды
      c.rect(30, 16, 4, 2, :metal)
      c.vline(33, 17, 2, :metal)
      c.vline(33, 19, 3, :blue)
      c.px(32, 21, :blue_lt)
      # мыло и полотенце
      c.rect(23, 16, 3, 3, :pink)
      c.px(24, 15, :grey)
      c.vline(52, 6, 2, :metal)
      c.rect(49, 8, 7, 12, :green)
      c.dither(49, 8, 7, 12, :green_dk)
      c.hline(49, 17, 7, :green_hi)
      # руки над раковиной
      c.rect(26, 20, 4, 2, :skin)
      c.rect(35, 20, 4, 2, :skin)
      c.dither(26, 20, 13, 2, :pink)
      # пол — шахматка
      c.rect(0, 24, 64, 12, :white)
      (24...36).step(3) { |y| (0...64).step(3) { |x| c.rect(x, y, 3, 3, :metal) if ((x + y) / 3).even? } }
      c.rect(29, 25, 6, 8, :white)
      c
    end

    def party
      c = Canvas.new(64, 36, :dusk)
      c.dither(0, 0, 64, 22, :wall)
      # гирлянда
      (2..62).each do |x|
        y = 3 + ((x - 32).abs / 8.0).round
        c.px(x, y, :grey_dk)
        c.px(x, y + 1, %i[lamp_hi pink blue_lt green_hi][x / 2 % 4]) if (x % 4).zero?
      end
      # шарики
      [ [ 8, 9, :red ], [ 13, 7, :blue ], [ 55, 8, :yellow ], [ 59, 11, :pink ] ].each do |x, y, col|
        c.disc(x, y, 2, col)
        c.px(x - 1, y - 1, :white)
        c.vline(x, y + 3, 5, :grey)
      end
      # окно-ночь
      c.rect(26, 6, 12, 10, :grey_dk)
      c.rect(27, 7, 10, 8, :night)
      c.px(30, 9, :lamp_hi)
      c.px(34, 12, :lamp_hi)
      # пол
      c.rect(0, 28, 64, 8, :wood_dk)
      c.dither(0, 30, 64, 6, :wood)
      # стол с угощениями
      c.rect(40, 21, 18, 2, :wood_hi)
      c.vline(42, 23, 5, :wood_dk)
      c.vline(55, 23, 5, :wood_dk)
      c.rect(43, 19, 4, 2, :cream)
      c.rect(49, 18, 2, 3, :red)
      c.rect(52, 19, 4, 2, :orange)
      # колонка
      c.rect(28, 20, 5, 8, :ink)
      c.disc(30, 25, 1, :grey)
      # гости
      [ [ 14, :purple, :hair ], [ 20, :green_dk, :hair_lt ], [ 35, :orange, :ink ], [ 46, :red, :hair ], [ 52, :blue_lt, :hair_lt ] ].each do |x, shirt, hair|
        Sprites.person(c, x, 19, shirt: shirt, hair: hair)
      end
      # главный герой у двери, с пакетом сока
      c.rect(0, 10, 5, 18, :wood)
      c.px(4, 19, :lamp)
      Sprites.person(c, 6, 19, shirt: :lamp, hair: :hair_lt)
      c.rect(11, 23, 2, 3, :green_hi)
      c
    end

    def bed_night
      c = Canvas.new(64, 36, :night)
      c.dither(0, 0, 64, 28, :deep)
      # окно с луной
      c.rect(40, 3, 16, 12, :grey_dk)
      c.rect(41, 4, 14, 10, :ink)
      c.disc(50, 8, 2, :cream)
      c.disc(51, 7, 2, :ink)
      c.px(44, 6, :lamp_hi)
      c.px(46, 11, :lamp_hi)
      # кровать с человеком
      c.rect(21, 20, 35, 7, :blue_dk)
      c.dither(21, 20, 35, 7, :purple)
      c.rect(21, 18, 9, 4, :cream)
      c.rect(23, 16, 5, 3, :skin)
      c.hline(23, 15, 5, :hair)
      c.px(24, 17, :ink)
      c.px(26, 17, :ink)
      c.rect(19, 16, 2, 13, :wood_dk)
      c.rect(56, 19, 2, 10, :wood_dk)
      c.rect(21, 27, 35, 2, :wood_dk)
      # тумбочка: часы 3:00 и светящийся телефон
      c.rect(1, 21, 17, 8, :wood)
      c.rect(1, 20, 17, 1, :wood_hi)
      c.rect(2, 9, 16, 7, :ink)
      text(c, 3, 10, "3:00", :red)
      c.vline(9, 16, 4, :grey_dk)
      c.rect(10, 19, 5, 1, :sky_hi)
      c.dither(9, 17, 7, 2, :blue_dk)
      # пол
      c.rect(0, 29, 64, 7, :deep)
      c.dither(0, 31, 64, 5, :dusk)
      c
    end

    def doorway
      c = Canvas.new(64, 36, :sky)
      c.rect(0, 0, 64, 6, :sky_hi)
      # фасад
      c.rect(8, 2, 56, 30, :red_dk)
      (8...64).step(6) { |x| (2...32).step(3) { |y| c.hline(x + (y % 6 == 2 ? 0 : 3), y, 5, :red) } }
      # окна
      [ 12, 48 ].each do |x|
        c.rect(x, 5, 9, 8, :cream)
        c.rect(x + 1, 6, 7, 6, :sky_hi)
        c.vline(x + 4, 6, 6, :cream)
      end
      # дверь подъезда
      c.rect(26, 8, 16, 24, :grey_dk)
      c.rect(28, 10, 12, 22, :wood_dk)
      c.rect(30, 12, 8, 6, :blue_dk)
      c.rect(36, 21, 3, 2, :metal)
      # «микробы», которые мерещатся на ручке
      [ [ 35, 19 ], [ 40, 20 ], [ 39, 24 ], [ 34, 23 ] ].each { |x, y| c.px(x, y, :green_hi) }
      # домофон
      c.rect(43, 18, 3, 5, :metal)
      c.px(44, 19, :red)
      # ступени и тротуар
      c.rect(22, 32, 24, 2, :metal)
      c.rect(0, 34, 64, 2, :grey)
      # человек с пакетом
      Sprites.person(c, 17, 23, shirt: :lamp, hair: :hair_lt)
      c.rect(22, 27, 3, 4, :white)
      c.px(23, 26, :green)
      c
    end

    def hero
      c = Canvas.new(48, 32, nil)
      # окно с ночным небом
      c.rect(4, 2, 40, 22, :cream)
      c.rect(6, 4, 36, 18, :night)
      c.dither(6, 4, 36, 6, :deep)
      [ [ 10, 7 ], [ 18, 5 ], [ 33, 8 ], [ 38, 6 ], [ 26, 10 ], [ 14, 14 ] ].each { |x, y| c.px(x, y, :lamp_hi) }
      c.disc(35, 13, 3, :cream)
      c.disc(36, 12, 2, :night)
      c.vline(24, 4, 18, :cream)
      # подоконник
      c.rect(0, 24, 48, 3, :wood_hi)
      c.rect(0, 27, 48, 2, :wood_dk)
      # свет лампы
      c.dither(6, 8, 18, 16, :glow)
      c.dither(9, 11, 12, 13, :wall_lit, 1)
      # лампа
      c.rect(12, 21, 6, 3, :wood)
      c.vline(14, 15, 6, :grey_dk)
      c.rect(10, 11, 10, 4, :lamp)
      c.hline(11, 10, 8, :lamp_hi)
      # кружка
      c.rect(28, 19, 6, 5, :red)
      c.vline(34, 20, 2, :red)
      c.vline(35, 20, 3, :red)
      c.hline(28, 19, 6, :red_dk)
      [ [ 30, 16 ], [ 31, 15 ], [ 30, 14 ], [ 32, 17 ] ].each { |x, y| c.px(x, y, :metal) }
      # растение
      c.sprite(38, 16, Sprites::PLANT, "g" => :green, "G" => :green_dk, "w" => :wood_hi)
      c
    end
  end
end
