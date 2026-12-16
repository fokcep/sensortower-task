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
  validate :title_and_content_are_strings

  # A subquery keeps "which dataset" and "its reviews" in one statement, so a
  # replacement committing in between cannot be observed, and lets SQLite
  # SEARCH the (review_dataset_id, app_id, review_date) index (a JOIN scanned it).
  scope :in_active_dataset, -> { where(review_dataset_id: ReviewDataset.where(active: true).select(:id)) }
  scope :for_app_between, ->(app_id, dates) { where(app_id: app_id, review_date: dates) }

  # [total, matching] for the current relation in one aggregate query. A review
  # matches when its normalized title or content contains +normalized_term+ as
  # a literal substring: instr() treats % _ and quotes as plain text. The term
  # is a bind parameter (with prepared statements, as in test and production;
  # development's query log tags disable them, so the adapter quotes it there).
  def self.keyword_counts(normalized_term)
    total, matches = pick(Arel.star.count, keyword_match(normalized_term).sum)
    [ total.to_i, matches.to_i ]
  end

  # CASE WHEN instr(normalized_title, ?) > 0 OR instr(normalized_content, ?) > 0 THEN 1 ELSE 0 END
  def self.keyword_match(normalized_term)
    term = Arel::Nodes::BindParam.new(
      ActiveRecord::Relation::QueryAttribute.new("term", normalized_term, ActiveModel::Type::String.new)
    )
    contains = ->(column) { Arel::Nodes::NamedFunction.new("instr", [ arel_table[column], term ]).gt(0) }
    Arel::Nodes::Case.new.when(contains.call(:normalized_title).or(contains.call(:normalized_content))).then(1).else(0)
  end
  private_class_method :keyword_match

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

  # nil becomes ""; any other non-string is stored by its string form but
  # fails validation, so it cannot be saved.
  def title=(value)
    track_text_type(:title, value)
    super(value.to_s)
    self.normalized_title = ReviewTextNormalizer.call(title)
  end

  def content=(value)
    track_text_type(:content, value)
    super(value.to_s)
    self.normalized_content = ReviewTextNormalizer.call(content)
  end

  private

  def track_text_type(attribute, value)
    @non_string_text ||= Set.new
    if value.nil? || value.is_a?(String)
      @non_string_text.delete(attribute)
    else
      @non_string_text.add(attribute)
    end
  end

  def title_and_content_are_strings
    @non_string_text&.each { |attribute| errors.add(attribute, "must be a string") }
  end
end
