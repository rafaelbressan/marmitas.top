require "test_helper"

class Web::PagesTest < ActionDispatch::IntegrationTest
  test "a home responde 200 e lista quem esta vendendo agora" do
    get root_path

    assert_response :ok
    assert_includes response.body, seller_profiles(:marli_marmitas).business_name
  end

  test "vender responde 200" do
    get vender_path

    assert_response :ok
    assert_includes response.body, "Você cozinha"
  end

  test "app responde 200" do
    get app_path

    assert_response :ok
  end

  test "privacidade responde 200" do
    get privacidade_path

    assert_response :ok
  end

  test "privacidade do marmiteiro responde 200" do
    get privacidade_marmiteiro_path

    assert_response :ok
  end

  test "termos responde 200" do
    get termos_path

    assert_response :ok
  end
end
