module Web
  class SellersController < BaseController
    before_action :set_seller

    REVIEWS_PER_PAGE = 10

    # GET /m/:slug — nunca tem hora nem lugar de agora no HTML principal: isso
    # mora so no Turbo Frame de #agora (docs/SITE.md §3.2, camada 2). Aqui so
    # entra o que e placa de comercio (camada 1): cardapio e os pontos salvos,
    # pelo nome, sem endereco nem coordenada.
    def show
      @menu = @seller.current_menu
      @locations = @seller.selling_locations.kept.pontos.order(:name)
      @reviews_preview = @seller.reviews.published.order(created_at: :desc).limit(3)
    end

    # GET /m/:slug/agora — Turbo Frame isolado, nunca indexado e nunca em
    # cache, porque e a unica parte da pagina que fala de agora.
    def agora
      response.headers["X-Robots-Tag"] = "noindex"
      response.headers["Cache-Control"] = "no-store"
      @location = public_location
      @roaming = @seller.broadcasting? && @seller.current_location&.roaming?
      render layout: false
    end

    # GET /m/:slug/zap — o numero nunca entra no HTML (docs/SITE.md §3.3): o
    # botao aponta para esta rota, que redireciona para o wa.me certo.
    def zap
      if @seller.whatsapp.blank?
        redirect_to seller_path(@seller)
        return
      end

      message = "Oi! Vi sua página no marmitas.top e queria saber o que você tem hoje."
      redirect_to "https://wa.me/#{@seller.whatsapp}?text=#{ERB::Util.url_encode(message)}",
                  allow_other_host: true
    end

    # GET /m/:slug/avaliacoes
    def avaliacoes
      @reviews = @seller.reviews.published.order(created_at: :desc).page(params[:page]).per(REVIEWS_PER_PAGE)
    end

    private

    def set_seller
      @seller = SellerProfile.kept.with_public_page.find_by!(slug: params[:slug])
    rescue ActiveRecord::RecordNotFound
      render "web/sellers/not_found", status: :not_found
    end

    # So o ponto salvo (kind "ponto") onde o turno esta aberto agora, nunca a
    # linha "circulando" nem os outros pontos salvos (docs/SITE.md §3.2, §3.6).
    def public_location
      return nil unless @seller.broadcasting?

      location = @seller.current_location
      location&.ponto? ? location : nil
    end
  end
end
