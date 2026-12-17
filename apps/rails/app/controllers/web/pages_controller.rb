module Web
  class PagesController < BaseController
    # GET /
    def home
      @vendendo_agora = SellerProfile.kept.with_public_page.broadcasting
                                      .order(last_active_at: :desc)
                                      .limit(6)
    end

    # GET /vender
    def vender
      @total_marmiteiros = SellerProfile.kept.with_public_page.count
      @total_cidades = SellerProfile.kept.with_public_page.distinct.count(:city)
      @exemplo = SellerProfile.kept.with_public_page.broadcasting.first ||
                 SellerProfile.kept.with_public_page.first
    end

    # GET /app
    def app
    end

    # GET /privacidade
    def privacidade
    end

    # GET /privacidade/o-que-aparece-de-voce
    def privacidade_marmiteiro
    end

    # GET /termos
    def termos
    end
  end
end
