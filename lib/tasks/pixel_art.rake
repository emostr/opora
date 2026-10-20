namespace :pixel_art do
  desc "Пересобрать пиксель-арт сцены в app/assets/images/scenes"
  task build: :environment do
    dir = Rails.root.join("app/assets/images/scenes")
    FileUtils.mkdir_p(dir)
    PixelArt::Scenes.all.each do |name, (title, canvas)|
      path = dir.join("#{name}.svg")
      File.write(path, canvas.to_svg(title: title))
      puts format("%-16s %6.1f КБ", name, File.size(path) / 1024.0)
    end
  end
end
