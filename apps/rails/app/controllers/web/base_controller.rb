module Web
  # `ApplicationController` (`app/controllers/application_controller.rb`) já é a
  # base de `api/v1` e herda de `ActionController::API`, sem views, sessão ou
  # flash. O site público precisa de tudo isso, então ganha sua própria base em
  # vez de herdar de `ApplicationController` — isolar as duas evita que uma
  # mudança de um lado (cookies, CSRF, layout) vaze para o outro.
  #
  # Não há login no site (docs/SITE.md §1) e a precisão do que aparece nunca
  # depende de quem está vendo — então, ao contrário de `api/v1`, não há Pundit
  # aqui: a regra de privacidade (nome do ponto, nunca endereço nem
  # coordenada) é fixa, não uma decisão por usuário.
  class BaseController < ActionController::Base
    layout "application"

    # So o site muda de locale — `api/v1` fica em `:en` (o default da
    # aplicacao), que e o que os testes existentes esperam.
    around_action :with_pt_br_locale

    private

    def with_pt_br_locale(&block)
      I18n.with_locale(:"pt-BR", &block)
    end
  end
end
