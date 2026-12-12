require "test_helper"

class ArticlesTest < ActionDispatch::IntegrationTest
  test "articles are public and can be filtered by topic and search terms" do
    get articles_path
    assert_response :success
    assert_select "main h1", "Статьи"
    assert_select "main h3", 50
    assert_select "footer p.bg-red-700", "Опора — инструмент психической самопомощи. Она не заменяет психотерапевта. Если Вас что-то тревожит, обратитесь к врачу."

    get articles_path, params: { category: "Тревога", q: "ПАНИЧЕСКИЕ АТАКИ" }
    assert_response :success
    assert_select "main a[href=?]", article_path("panicheskie-ataki")
    assert_select "main a[href=?]", article_path("angedoniya"), count: 0
  end

  test "every imported article renders with its original title" do
    Article.all.each do |article|
      get article_path(article.fetch("slug"))
      assert_response :success
      assert_select "main h1", article.fetch("title")
    end
  end

  test "an article preserves sources, related links, tables and exercises" do
    get article_path("kak-ustroena-trevoga")

    assert_response :success
    assert_select "main table th", "Симптом"
    assert_select "main details summary", "Дыхание с длинным выдохом"
    assert_select "main h2", "Источники"
    assert_select "main a[href=?]", article_path("panicheskie-ataki")
  end

  test "unknown article returns not found" do
    get article_path("unknown")
    assert_response :not_found
  end

  test "old library addresses redirect to the imported content" do
    get "/library"
    assert_redirected_to articles_path

    get "/guides/kak-ustroena-trevoga"
    assert_redirected_to article_path("kak-ustroena-trevoga")
  end
end
