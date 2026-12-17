require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Backend
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Version the schema as db/structure.sql instead of db/schema.rb. The Ruby
    # dumper cannot represent the PostGIS `geography` column of
    # `selling_locations` and drops the whole table from the dump, which means a
    # database created with db:prepare or db:schema:load has no selling
    # locations. structure.sql is a plain pg_dump and keeps everything.
    config.active_record.schema_format = :sql

    # BRES-114: a partir da etapa 4 o Rails tambem renderiza o site publico
    # (Hotwire + Tailwind). `api/v1` continua intocado — ele tem a propria
    # base (`ApplicationController < ActionController::API`), que nao muda
    # com esta flag. Desligar `api_only` so restaura o stack de middleware
    # completo (cookies, sessao, flash) para quem precisa dele:
    # `Web::BaseController`, usado pelas paginas publicas.
    config.api_only = false

    # Default continua `:en` (os testes de api/v1 esperam as mensagens do
    # Rails em ingles). O site publico troca para `pt-BR` por request, em
    # `Web::BaseController` — por isso precisa estar entre os locales
    # disponiveis.
    config.i18n.available_locales = [ :en, :"pt-BR" ]

    # URL estavel para `og:image` (docs/SITE.md §7.9): o padrao do Active
    # Storage (`rails_storage_redirect`) gera URL assinada com expiracao, e o
    # WhatsApp e o Google guardam a `og:image` por dias — a previa do link
    # quebra sozinha depois de um tempo. O proxy nao expira.
    config.active_storage.resolve_model_to_route = :rails_storage_proxy
  end
end
