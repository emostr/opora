class ArticlesController < ApplicationController
  allow_unauthenticated_access

  def index
    @categories = Article.all.pluck("category").uniq
    @category = params[:category].to_s
    @query = params[:q].to_s.strip
    terms = @query.downcase.split

    @articles = Article.all.select do |article|
      next false if @category.present? && article["category"] != @category

      text = [ *article.values_at("title", "lead", "category", "approach"), *article["tags"] ].join(" ").downcase
      terms.all? { |term| text.include?(term) }
    end
  end

  def show
    @article = Article.find(params[:slug])
    @related = @article.fetch("related", []).filter_map do |slug|
      Article.all.find { |article| article["slug"] == slug }
    end
  end
end
