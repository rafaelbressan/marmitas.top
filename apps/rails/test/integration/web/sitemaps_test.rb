require "test_helper"

class Web::SitemapsTest < ActionDispatch::IntegrationTest
  test "o sitemap lista quem tem a pagina ligada e nao lista quem desligou" do
    get sitemap_path

    assert_response :ok
    assert_equal "application/xml", response.media_type
    assert_includes response.body, seller_path(seller_profiles(:marli_marmitas))
    assert_not_includes response.body, seller_path(seller_profiles(:livia_desligada))
  end

  test "robots.txt bloqueia agora e zap, mas libera o resto" do
    get "/robots.txt"

    assert_response :ok
    assert_includes response.body, "Disallow: /m/*/agora"
    assert_includes response.body, "Disallow: /m/*/zap"
  end
end
