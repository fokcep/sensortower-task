# One source row of a review dataset. Identical source rows are kept as
# separate reviews, distinguished by their position in the source file.
# Original title and content are stored unchanged next to their normalized
# matching form (see ReviewTextNormalizer).
class Review < ApplicationRecord
  MAX_APP_ID_LENGTH = 255
  RATINGS = (1..5)
  COUNTRY_FORMAT = /\A[A-Z]{2}\z/

  belongs_to :review_dataset

  normalizes :country, with: ->(country) { country.strip.upcase(:ascii) }

  validates :source_position, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                              uniqueness: { scope: :review_dataset_id }
  validates :app_id, presence: true, length: { maximum: MAX_APP_ID_LENGTH }
  validates :review_date, presence: true
  validates :country, format: { with: COUNTRY_FORMAT }
  validates :rating, numericality: { only_integer: true, in: RATINGS }

  # Integer IDs become decimal strings; string IDs are trimmed but keep their
  # case and leading zeros. Anything else (non-positive or fractional numbers,
  # booleans, arrays, blank strings) becomes nil and fails validation.
  def self.normalize_app_id(value)
    case value
    when Integer then value.to_s if value.positive?
    when String then value.strip.presence
    end
  end

  def app_id=(value)
    super(self.class.normalize_app_id(value))
  end

  def title=(value)
    super(value.to_s)
    self.normalized_title = ReviewTextNormalizer.call(title)
  end

  def content=(value)
    super(value.to_s)
    self.normalized_content = ReviewTextNormalizer.call(content)
  end
end
