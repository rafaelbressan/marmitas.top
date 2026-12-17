# A pagina do marmiteiro (BRES-114, docs/SITE.md §7.1) precisa de um endereco
# proprio e estavel: `/m/42` o marmiteiro nao manda no zap e o Google nao
# entende. Backfill deterministico a partir de `business_name`, com o `id`
# como desempate quando duas marmiteiros geram o mesmo slug base.
class AddSlugToSellerProfiles < ActiveRecord::Migration[8.1]
  class MigrationSellerProfile < ActiveRecord::Base
    self.table_name = "seller_profiles"
  end

  def up
    add_column :seller_profiles, :slug, :string

    MigrationSellerProfile.reset_column_information
    seen = Hash.new(0)

    MigrationSellerProfile.order(:id).find_each do |seller|
      base = seller.business_name.to_s.parameterize
      base = "marmiteiro" if base.blank?
      seen[base] += 1
      slug = seen[base] == 1 ? base : "#{base}-#{seller.id}"
      MigrationSellerProfile.where(id: seller.id).update_all(slug: slug)
    end

    change_column_null :seller_profiles, :slug, false
    add_index :seller_profiles, :slug, unique: true
  end

  def down
    remove_index :seller_profiles, :slug
    remove_column :seller_profiles, :slug
  end
end
