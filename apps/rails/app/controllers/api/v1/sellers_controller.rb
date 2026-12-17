module Api
  module V1
    class SellersController < BaseController
      skip_before_action :authenticate_user!, only: [ :index, :show, :nearby ]

      # GET /api/v1/sellers
      def index
        authorize SellerProfile, :index?

        # BRES-129: `verified` e selo, nao portao de descoberta.
        @sellers = SellerProfile.kept.includes(:user)
        @sellers = apply_filters(@sellers)

        # Prioritize favorited sellers if user is authenticated
        favorited_ids = current_user.present? ? current_user.favorited_sellers.pluck(:id) : []
        if favorited_ids.any?
          # Bind the ids instead of interpolating them: `Arel.sql` disables the
          # quoting Active Record would otherwise apply, so the list has to be
          # sanitized before it reaches the ORDER BY (brakeman SQL injection).
          favorites_first = SellerProfile.sanitize_sql_array(
            [ "CASE WHEN seller_profiles.id IN (?) THEN 0 ELSE 1 END", favorited_ids ]
          )
          @sellers = @sellers.order(Arel.sql(favorites_first), created_at: :desc)
        end

        @sellers = @sellers.page(params[:page]).per(params[:per_page] || 20)

        render json: {
          sellers: @sellers.map { |seller| seller_summary(seller) },
          pagination: pagination_meta(@sellers)
        }, status: :ok
      end

      # GET /api/v1/sellers/:id
      def show
        @seller = SellerProfile.kept.find(params[:id])
        authorize @seller, :show?
        render json: { seller: seller_detail(@seller) }, status: :ok
      rescue ActiveRecord::RecordNotFound
        skip_authorization
        render json: { error: "Seller not found" }, status: :not_found
      end

      # GET /api/v1/sellers/nearby
      def nearby
        authorize SellerProfile, :nearby?

        unless params[:latitude] && params[:longitude]
          return render json: { error: "Latitude and longitude required" }, status: :bad_request
        end

        lat = params[:latitude].to_f
        lng = params[:longitude].to_f
        radius = params[:radius]&.to_f || 5.0

        # Use PostGIS-based nearby search
        @sellers = SellerProfile.kept
                                 .nearby(lat, lng, radius)
                                 .includes(:user, :current_location)
                                 .limit(50)

        # Apply favorited sellers priority
        if current_user.present?
          favorited_ids = current_user.favorited_sellers.pluck(:id)

          # Re-sort to prioritize favorited sellers, then by distance
          sellers_array = @sellers.to_a
          favorited_sellers = sellers_array.select { |s| favorited_ids.include?(s.id) }
          non_favorited_sellers = sellers_array.reject { |s| favorited_ids.include?(s.id) }

          @sellers = favorited_sellers + non_favorited_sellers
        end

        render json: {
          sellers: @sellers.map { |seller| seller_summary(seller, include_distance: true) },
          search_params: {
            latitude: lat,
            longitude: lng,
            radius_km: radius
          }
        }, status: :ok
      end

      private

      def apply_filters(scope)
        scope = scope.where(city: params[:city]) if params[:city].present?
        scope = scope.where("average_rating >= ?", params[:min_rating]) if params[:min_rating].present?
        scope = scope.broadcasting if params[:active_only] == "true"
        scope
      end

      def seller_summary(seller, include_distance: false)
        summary = {
          id: seller.id,
          business_name: seller.business_name,
          bio: seller.bio&.truncate(150),
          city: seller.city,
          state: seller.state,
          average_rating: seller.average_rating.to_f,
          reviews_count: seller.reviews_count,
          followers_count: seller.followers_count,
          favorites_count: seller.favorites_count,
          verified: seller.verified,
          currently_active: seller.broadcasting?,
          has_current_menu: seller.current_menu.present?
        }

        # Include distance if available (from nearby search)
        if include_distance && seller.respond_to?(:distance_km)
          summary[:distance_km] = seller.distance_km.to_f.round(2)
        end

        # Include current location for map display
        if live_position_visible?(seller.current_location)
          summary[:current_location] = {
            id: seller.current_location.id,
            name: seller.current_location.name,
            address: seller.current_location.address,
            latitude: seller.current_location.latitude,
            longitude: seller.current_location.longitude
          }
        end

        summary[:is_favorited] = current_user.favorited?(seller) if current_user.present?
        summary
      end

      def seller_detail(seller)
        location = current_public_location(seller)
        current_location_summary = location ? public_location_summary(seller, location) : nil

        detail = {
          id: seller.id,
          business_name: seller.business_name,
          bio: seller.bio,
          city: seller.city,
          state: seller.state,
          operating_hours: seller.operating_hours,
          average_rating: seller.average_rating.to_f,
          reviews_count: seller.reviews_count,
          followers_count: seller.followers_count,
          favorites_count: seller.favorites_count,
          verified: seller.verified,
          currently_active: seller.broadcasting?,
          last_active_at: seller.last_active_at,
          arrived_at: seller.arrived_at,
          leaving_at: seller.leaving_at,
          current_menu: seller.current_menu ? menu_summary(seller.current_menu) : nil,
          current_location: current_location_summary,
          # So o ponto salvo (kind "ponto") onde o turno esta aberto agora. A
          # linha "circulando" nao e um lugar publicado, e os outros pontos
          # salvos sao do dono, nao do publico (BRES-136).
          selling_locations: (location&.ponto? && current_location_summary) ? [ current_location_summary ] : []
        }

        if policy(seller).contact_visible?
          detail[:phone] = seller.phone
          detail[:whatsapp] = seller.whatsapp
        end

        detail[:is_favorited] = current_user.favorited?(seller) if current_user.present?
        detail
      end

      # O turno tem que estar aberto de verdade (`broadcasting?` confere
      # `leaving_at`, ja que `auto_shutoff_if_expired!` nao roda em request de
      # leitura) e a linha "circulando" continua reservada a quem tem token
      # (`live_position_visible?`).
      def current_public_location(seller)
        return nil unless seller.broadcasting?

        location = seller.current_location
        return nil unless live_position_visible?(location)

        location
      end

      # Sem token, so nome do ponto: sem endereco de texto livre e sem
      # coordenada exata (BRES-136).
      def public_location_summary(seller, location)
        summary = { id: location.id, name: location.name }
        return summary unless policy(seller).precise_location_visible?

        summary.merge(
          address: location.address,
          latitude: location.latitude.to_f,
          longitude: location.longitude.to_f
        )
      end

      def menu_summary(menu)
        {
          id: menu.id,
          title: menu.title,
          description: menu.description,
          available_from: menu.available_from,
          available_until: menu.available_until,
          dishes_count: menu.weekly_menu_dishes.kept.count,
          total_available_quantity: menu.total_available_quantity
        }
      end

      def pagination_meta(collection)
        {
          current_page: collection.current_page,
          total_pages: collection.total_pages,
          total_count: collection.total_count,
          per_page: collection.limit_value
        }
      end
    end
  end
end
