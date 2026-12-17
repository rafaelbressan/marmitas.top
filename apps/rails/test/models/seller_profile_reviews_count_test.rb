require "test_helper"

# BRES-104: `reviews_count` tinha duas fontes de verdade. O `counter_cache` em
# `Review#belongs_to :seller_profile` contava TODAS as reviews (inclusive em
# moderacao ou removidas). `SellerProfile#recalculate_ratings!` gravava so as
# PUBLICADAS, mas so quando havia 5 ou mais — abaixo disso o metodo retornava
# cedo e deixava o valor que o counter_cache tinha escrito.
#
# A fonte de verdade escolhida e `recalculate_ratings!`: e o unico lugar que
# sabe a regra de negocio (so publicada conta). O counter_cache saiu do
# `belongs_to`.
class SellerProfileReviewsCountTest < ActiveSupport::TestCase
  test "review criada em moderacao nao conta para reviews_count" do
    seller = seller_profiles(:bia_novata)
    assert_equal 0, seller.reviews_count

    Review.create!(
      user: users(:diego),
      seller_profile: seller,
      rating: 3,
      encounter_date: Date.current,
      moderation_status: "under_review"
    )

    assert_equal 0, seller.reload.reviews_count
  end

  test "review removida por admin sai de reviews_count" do
    seller = seller_profiles(:bia_novata)

    review = Review.create!(
      user: users(:diego),
      seller_profile: seller,
      rating: 4,
      encounter_date: Date.current,
      moderation_status: "published"
    )
    assert_equal 1, seller.reload.reviews_count

    review.remove!(users(:admin), "Conteudo ofensivo")

    assert_equal 0, seller.reload.reviews_count
  end

  test "destruir review publicada nao deixa residuo de review em moderacao em reviews_count" do
    seller = seller_profiles(:bia_novata)

    # Uma review em moderacao nunca deve contar — mas inflava o counter_cache.
    Review.create!(
      user: users(:diego),
      seller_profile: seller,
      rating: 3,
      encounter_date: Date.current,
      moderation_status: "under_review"
    )

    publicada = Review.create!(
      user: users(:carla),
      seller_profile: seller,
      rating: 4,
      encounter_date: Date.current,
      moderation_status: "published"
    )
    assert_equal 1, seller.reload.reviews_count

    publicada.destroy

    assert_equal 0, seller.reload.reviews_count
  end

  test "cruzar a fronteira de 5 avaliacoes publicadas liga e desliga a nota exibida" do
    seller = seller_profiles(:bia_novata)
    autor = users(:diego)

    Review.create!(
      user: users(:carla),
      seller_profile: seller,
      rating: 3,
      encounter_date: Date.current,
      moderation_status: "under_review"
    )

    4.times do |i|
      Review.create!(
        user: autor,
        seller_profile: seller,
        rating: 4,
        encounter_date: Date.current - i.days,
        moderation_status: "published"
      )
    end
    seller.reload
    assert_equal 4, seller.reviews_count
    assert_not seller.display_rating?

    quinta = Review.create!(
      user: autor,
      seller_profile: seller,
      rating: 5,
      comment: "Virou minha favorita.",
      encounter_date: Date.current - 4.days,
      moderation_status: "published"
    )
    seller.reload
    assert_equal 5, seller.reviews_count
    assert seller.display_rating?

    quinta.destroy
    seller.reload
    assert_equal 4, seller.reviews_count
    assert_not seller.display_rating?
  end
end
