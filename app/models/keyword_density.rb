# The share of an app's reviews, in an inclusive date range of the active
# dataset, whose title or content mentions a term. Each review counts once.
class KeywordDensity
  attr_reader :total_reviews, :matching_reviews

  # +params+ is a valid KeywordDensityParams. One aggregate query.
  def self.for(params)
    total, matching = Review.in_active_dataset
                            .for_app_between(params.app_id, params.date_range)
                            .keyword_counts(params.normalized_term)
    new(total_reviews: total, matching_reviews: matching)
  end

  def initialize(total_reviews:, matching_reviews:)
    @total_reviews = total_reviews
    @matching_reviews = matching_reviews
  end

  # matching / total * 100, rounded to four decimals; nil when there are no reviews.
  def density_percent
    return if total_reviews.zero?

    (matching_reviews * 100.0 / total_reviews).round(4)
  end

  def to_h
    { total_reviews: total_reviews, matching_reviews: matching_reviews, density_percent: density_percent }
  end
end
