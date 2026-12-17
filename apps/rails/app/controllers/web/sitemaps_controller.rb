module Web
  class SitemapsController < BaseController
    # GET /sitemap.xml — so marmiteiros com a pagina ligada (docs/SITE.md §4,
    # infraestrutura de site).
    def show
      @sellers = SellerProfile.kept.with_public_page.order(:slug)

      respond_to do |format|
        format.xml { render layout: false }
      end
    end
  end
end
