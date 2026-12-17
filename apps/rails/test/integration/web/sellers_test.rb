require "test_helper"

# BRES-114: a pagina publica do marmiteiro. O HTML principal (o que o Google
# guarda) nunca pode ter telefone, whatsapp, endereco de texto livre,
# coordenada exata ou a hora/lugar de "agora" — isso tudo mora so no Turbo
# Frame de `#agora`, que responde `noindex` e `no-store` (docs/SITE.md §3.2).
class Web::SellersTest < ActionDispatch::IntegrationTest
  test "a pagina principal responde 200 com o cardapio de hoje" do
    rita = seller_profiles(:rita_prato_feito)
    get seller_path(rita)

    assert_response :ok
    assert_includes response.body, rita.business_name
    assert_includes response.body, "Prato feito caseiro"
    assert_includes response.body, "R$ 18"
  end

  test "a pagina principal nunca mostra telefone, whatsapp, endereco ou coordenada" do
    marli = seller_profiles(:marli_marmitas)
    get seller_path(marli)

    assert_response :ok
    assert_not_includes response.body, marli.phone
    assert_not_includes response.body, marli.whatsapp
    assert_not_includes response.body, "Largo do Machado, Catete" # endereco de texto livre
    assert_not_includes response.body, "-22.9295" # latitude exata
    assert_not_includes response.body, "-43.1774" # longitude exata
  end

  test "a pagina principal nao tem hora nem lugar de agora: isso mora so no turbo frame" do
    marli = seller_profiles(:marli_marmitas)
    get seller_path(marli)

    assert_response :ok
    assert_not_includes response.body, "Chegou às"
    assert_not_includes response.body, "Vendendo agora na"
  end

  test "sem cardapio hoje, a pagina diz que ele ainda nao disse o que tem" do
    bia = seller_profiles(:bia_novata)
    get seller_path(bia)

    assert_response :ok
    assert_includes response.body, "ainda não disse o que tem hoje"
  end

  test "sem nenhuma avaliacao, a pagina diz que ninguem avaliou ainda" do
    bia = seller_profiles(:bia_novata)
    get seller_path(bia)

    assert_response :ok
    assert_includes response.body, "Ninguém avaliou ainda"
  end

  test "com avaliacoes publicadas, a pagina mostra nota e link para todas" do
    rita = seller_profiles(:rita_prato_feito)
    get seller_path(rita)

    assert_response :ok
    assert_includes response.body, "4.2"
    assert_includes response.body, "Ver as 5 avaliações"
  end

  test "marmiteiro inexistente responde 404" do
    get "/m/nao-existe"

    assert_response :not_found
    assert_includes response.body, "não está aqui"
  end

  test "marmiteiro com a pagina desligada responde 404" do
    livia = seller_profiles(:livia_desligada)
    get seller_path(livia)

    assert_response :not_found
  end

  test "o turbo frame de agora mostra o ponto quando o turno esta aberto num ponto fixo" do
    marli = seller_profiles(:marli_marmitas)
    get seller_agora_path(marli)

    assert_response :ok
    assert_equal "noindex", response.headers["X-Robots-Tag"]
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_includes response.body, "Vendendo agora na Largo do Machado, Rio de Janeiro"
    assert_includes response.body, "Chegou às"
  end

  test "o turbo frame de agora mostra so a cidade para quem esta circulando, nunca a coordenada" do
    neide = seller_profiles(:neide_ambulante)
    get seller_agora_path(neide)

    assert_response :ok
    assert_includes response.body, "Circulando pelo Rio de Janeiro agora"
    assert_not_includes response.body, "-22.927" # latitude ao vivo do ambulante
    assert_not_includes response.body, "-43.178" # longitude ao vivo do ambulante
  end

  test "o turbo frame de agora diz que o turno esta fechado" do
    jorge = seller_profiles(:jorge_quentinhas)
    get seller_agora_path(jorge)

    assert_response :ok
    assert_includes response.body, "Não está vendendo agora"
  end

  test "zap redireciona para o wa.me com a mensagem, sem publicar o numero antes" do
    marli = seller_profiles(:marli_marmitas)
    get seller_zap_path(marli)

    assert_response :found
    assert_match %r{\Ahttps://wa\.me/#{marli.whatsapp}\?text=}, response.location
  end

  test "zap sem whatsapp cadastrado volta para a pagina do marmiteiro" do
    bia = seller_profiles(:bia_novata)
    get seller_zap_path(bia)

    assert_redirected_to seller_path(bia)
  end

  test "avaliacoes lista os comentarios com nome reduzido, nunca o nome completo" do
    rita = seller_profiles(:rita_prato_feito)
    get seller_avaliacoes_path(rita)

    assert_response :ok
    assert_includes response.body, "Tiao A."
    assert_not_includes response.body, "Tiao Alves"
  end
end
