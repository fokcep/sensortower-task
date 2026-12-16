require "json"

# Parses and validates the supplied review JSON before anything is written.
# Each source row becomes an attribute hash ready for Review.insert_all!.
# Problems are reported by row position and field, never with the offending
# value or any review text.
class ReviewSnapshot
  class Invalid < StandardError
    attr_reader :problems

    def initialize(problems)
      @problems = problems
      super("snapshot is invalid (#{problems.size} #{"problem".pluralize(problems.size)})")
    end
  end

  INSERT_COLUMNS = %i[
    source_position app_id review_date country rating title content normalized_title normalized_content
  ].freeze
  DATE_FORMAT = /\A\d{4}-\d{2}-\d{2}\z/
  COUNTRY_FORMAT = /\A[A-Za-z]{2}\z/
  FIELD_RULES = {
    "app_id" => "must be a positive integer or a non-blank string of at most #{Review::MAX_APP_ID_LENGTH} characters",
    "date" => "must be a real calendar date in YYYY-MM-DD format",
    "country" => "must be a two-letter country code",
    "rating" => "must be an integer from #{Review::RATINGS.min} to #{Review::RATINGS.max}",
    "title" => "must be a string or null",
    "content" => "must be a string or null"
  }.freeze

  attr_reader :rows

  def self.parse(bytes) = new(bytes)

  def initialize(bytes)
    problems = []
    @rows = read_reviews(bytes).each_with_index.filter_map do |raw, position|
      row_problems = problems_in(raw, position)
      problems.concat(row_problems)
      attributes_for(raw, position) if row_problems.empty?
    end
    raise Invalid, problems if problems.any?
  end

  private

  def read_reviews(bytes)
    text = bytes.dup.force_encoding(Encoding::UTF_8)
    raise Invalid, [ "file is not valid UTF-8" ] unless text.valid_encoding?

    document = JSON.parse(text)
    reviews = document["reviews"] if document.is_a?(Hash)
    raise Invalid, [ "top level must be an object with a reviews array" ] unless reviews.is_a?(Array)
    raise Invalid, [ "reviews array must contain at least one review" ] if reviews.empty?

    reviews
  rescue JSON::ParserError
    raise Invalid, [ "file is not valid JSON" ]
  end

  def problems_in(raw, position)
    return [ "reviews[#{position}]: must be an object" ] unless raw.is_a?(Hash)

    FIELD_RULES.filter_map do |field, rule|
      "reviews[#{position}].#{field}: #{rule}" unless valid_field?(field, raw[field])
    end
  end

  def valid_field?(field, value)
    case field
    when "app_id" then app_id(value).present?
    when "date" then date(value).present?
    when "country" then value.is_a?(String) && value.match?(COUNTRY_FORMAT)
    when "rating" then value.is_a?(Integer) && Review::RATINGS.cover?(value)
    else value.nil? || value.is_a?(String)
    end
  end

  def app_id(value)
    id = Review.normalize_app_id(value)
    id if id && id.length <= Review::MAX_APP_ID_LENGTH
  end

  def date(value)
    Date.iso8601(value) if value.is_a?(String) && value.match?(DATE_FORMAT)
  rescue Date::Error
    nil
  end

  # Normalization (app ID, country, title/content and their matching form) is
  # done by the Review writers, so insert_all! stores exactly what Review would.
  def attributes_for(raw, position)
    review = Review.new(
      source_position: position, app_id: raw["app_id"], review_date: date(raw["date"]), country: raw["country"],
      rating: raw["rating"], title: raw["title"], content: raw["content"]
    )
    review.attributes.symbolize_keys.slice(*INSERT_COLUMNS)
  end
end
