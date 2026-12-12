class Article
  CONTENT = Rails.root.join("db/content")

  def self.all
    @articles ||= CONTENT.glob("articles/*.yml").map { |file| YAML.safe_load_file(file, freeze: true) }
                         .sort_by { |article| article.values_at("category_order", "position", "slug") }.freeze
  end

  def self.find(slug)
    all.find { |article| article.fetch("slug") == slug } ||
      raise(ActiveRecord::RecordNotFound, "Article #{slug.inspect} not found")
  end

  def self.exercises
    @exercises ||= CONTENT.glob("article_exercises/*.yml").to_h do |file|
      exercise = YAML.safe_load_file(file, freeze: true)
      [ exercise.fetch("slug"), exercise ]
    end.freeze
  end
end
