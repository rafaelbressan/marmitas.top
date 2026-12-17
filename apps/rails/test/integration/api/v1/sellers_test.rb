require "test_helper"

# BRES-136: `GET /api/v1/sellers/:id` respondia sem token e vazava telefone,
# whatsapp e a lista inteira de pontos salvos com coordenada exata — inclusive
# os pontos onde o marmiteiro nao esta agora.
#
# index, show e nearby respondem sem token (SellerProfilePolicy).
# BRES-129: `verified` e selo, nao portao de descoberta. Os testes do fim
# cobrem `GET /api/v1/sellers` e `/nearby` com um marmiteiro nunca verificado;
# o mapa esta em `map_test.rb`.
class Api::V1::SellersTest < ActionDispatch::IntegrationTest
  CATETE = { latitude: -22.929500, longitude: -43.177400, radius: 5 }.freeze

  test "sem token, o perfil nao entrega telefone nem whatsapp" do
    get "/api/v1/sellers/#{seller_profiles(:marli_marmitas).id}"

    assert_response :ok
    seller = response.parsed_body["seller"]
    assert_not seller.key?("phone")
    assert_not seller.key?("whatsapp")
  end

  test "com token, o perfil entrega telefone e whatsapp" do
    marli = seller_profiles(:marli_marmitas)
    get "/api/v1/sellers/#{marli.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]
    assert_equal marli.phone, seller["phone"]
    assert_equal marli.whatsapp, seller["whatsapp"]
  end

  test "sem token, o ponto atual sai sem endereco nem coordenada" do
    get "/api/v1/sellers/#{seller_profiles(:marli_marmitas).id}"

    assert_response :ok
    seller = response.parsed_body["seller"]

    assert_equal "Largo do Machado", seller.dig("current_location", "name")
    assert_not seller["current_location"].key?("address")
    assert_not seller["current_location"].key?("latitude")
    assert_not seller["current_location"].key?("longitude")

    assert_equal 1, seller["selling_locations"].length
    assert_not seller["selling_locations"].first.key?("latitude")
  end

  test "com token, o ponto atual sai com endereco e coordenada exata" do
    marli = seller_profiles(:marli_marmitas)
    get "/api/v1/sellers/#{marli.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]

    assert_equal marli.current_location.address, seller.dig("current_location", "address")
    assert_in_delta marli.current_location.latitude.to_f, seller.dig("current_location", "latitude"), 0.000001
    assert_in_delta marli.current_location.longitude.to_f, seller.dig("current_location", "longitude"), 0.000001
  end

  test "so o ponto atual aparece — os outros pontos salvos do dono ficam de fora" do
    marli = seller_profiles(:marli_marmitas)
    assert marli.selling_locations.kept.pontos.count > 1, "a fixture precisa ter mais de um ponto para este teste valer algo"

    get "/api/v1/sellers/#{marli.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]

    assert_equal 1, seller["selling_locations"].length
    assert_equal marli.current_location.name, seller["selling_locations"].first["name"]
  end

  test "turno fechado: nem o ponto atual aparece" do
    jorge = seller_profiles(:jorge_quentinhas)
    assert_not jorge.broadcasting?

    get "/api/v1/sellers/#{jorge.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]
    assert_nil seller["current_location"]
    assert_empty seller["selling_locations"]
  end

  test "anuncio vencido some do perfil publico mesmo sem o job ter rodado" do
    tiao = seller_profiles(:tiao_vencido)
    assert tiao.currently_active, "no banco ele continua ligado: e o job que nao rodou"

    get "/api/v1/sellers/#{tiao.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]
    assert_nil seller["current_location"]
    assert_empty seller["selling_locations"]
  end

  test "circulando nao entra em selling_locations, nem para quem tem token" do
    neide = seller_profiles(:neide_ambulante)
    get "/api/v1/sellers/#{neide.id}", headers: auth_headers(users(:carla))

    assert_response :ok
    seller = response.parsed_body["seller"]
    assert_equal "circulando", neide.current_location.kind
    assert_not_nil seller["current_location"]
    assert_empty seller["selling_locations"]
  end

  test "index sem token lista os marmiteiros verificados" do
    get "/api/v1/sellers"

    assert_response :ok
    nomes = json_response["sellers"].map { |s| s["business_name"] }

    assert_includes nomes, seller_profiles(:marli_marmitas).business_name
    assert_includes nomes, seller_profiles(:ana_verdinha).business_name
  end

  test "show devolve a ficha do marmiteiro verificado" do
    marli = seller_profiles(:marli_marmitas)

    get "/api/v1/sellers/#{marli.id}"

    assert_response :ok
    seller = json_response["seller"]

    assert_equal marli.id, seller["id"]
    assert_equal marli.business_name, seller["business_name"]
    assert_equal marli.city, seller["city"]
    assert_equal marli.average_rating.to_f, seller["average_rating"]
  end

  test "show de id inexistente e 404" do
    get "/api/v1/sellers/0"

    assert_response :not_found
    assert_equal "Seller not found", json_response["error"]
  end

  test "nearby com lat/lng encontra quem esta perto e anunciando" do
    get "/api/v1/sellers/nearby", params: CATETE

    assert_response :ok
    nomes = json_response["sellers"].map { |s| s["business_name"] }

    assert_includes nomes, seller_profiles(:marli_marmitas).business_name
    assert_equal CATETE[:latitude], json_response.dig("search_params", "latitude")
    assert_equal CATETE[:longitude], json_response.dig("search_params", "longitude")
  end

  test "nearby sem lat/lng e 400" do
    get "/api/v1/sellers/nearby"

    assert_response :bad_request
    assert_equal "Latitude and longitude required", json_response["error"]
  end

  test "GET /api/v1/sellers mostra marmiteiro ativo e nunca verificado" do
    get "/api/v1/sellers"

    assert_response :ok
    nomes = json_response["sellers"].map { |s| s["business_name"] }

    assert_includes nomes, seller_profiles(:paulo_novo).business_name
  end

  test "GET /api/v1/sellers/nearby mostra o nao verificado e mantem a ordem por distancia" do
    get "/api/v1/sellers/nearby", params: CATETE

    assert_response :ok
    sellers = json_response["sellers"]
    nomes = sellers.map { |s| s["business_name"] }

    assert_includes nomes, seller_profiles(:paulo_novo).business_name

    marli_idx = nomes.index(seller_profiles(:marli_marmitas).business_name)
    paulo_idx = nomes.index(seller_profiles(:paulo_novo).business_name)

    assert marli_idx < paulo_idx, "a Marli (mais perto) tem que vir antes do Paulo (mais longe), sem ligacao com `verified`"
  end

  test "GET /api/v1/sellers/nearby nao mostra quem nao esta anunciando" do
    get "/api/v1/sellers/nearby", params: CATETE

    assert_response :ok
    nomes = json_response["sellers"].map { |s| s["business_name"] }

    assert_not_includes nomes, seller_profiles(:jorge_quentinhas).business_name
  end
end
