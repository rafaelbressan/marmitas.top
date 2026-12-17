# Consentimento de pagina publica (BRES-114, docs/SITE.md §3.5 e §8). Decisao
# do Rafael em 07/09/2026: a pagina nasce ligada, com chave para desligar no
# app — por isso o default e `true`, inclusive para quem ja existe no banco.
class AddPublicPageToSellerProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :seller_profiles, :public_page, :boolean, null: false, default: true
  end
end
