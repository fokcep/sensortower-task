# Validates the query parameters of GET /api/v1/keyword-density.
#
# Every value must be a single string (arrays and objects are rejected). The
# term may be sent as keyword_term or as its alias term, not both; errors are
# keyed by the parameter name the client used. app_id and the term are trimmed
# (the term keeps its case for the response) and length-checked after trimming.
# Dates are real YYYY-MM-DD dates and the range is inclusive.
class KeywordDensityParams
  include ActiveModel::Validations

  NAMES = %i[app_id start_date end_date keyword_term term].freeze
  MAX_TERM_LENGTH = 200
  DATE_FORMAT = /\A\d{4}-\d{2}-\d{2}\z/

  validate :check_app_id, :check_dates, :check_term

  def initialize(raw)
    @raw = raw.to_h.symbolize_keys.slice(*NAMES)
  end

  def app_id = trimmed(:app_id)
  def keyword_term = trimmed(term_name)
  def normalized_term = ReviewTextNormalizer.call(keyword_term)
  def date_range = date(:start_date)..date(:end_date)

  # The validated request fields as echoed in the response.
  def to_h
    { app_id: app_id, start_date: @raw[:start_date], end_date: @raw[:end_date], keyword_term: keyword_term }
  end

  private

  def term_name = @raw[:keyword_term].nil? && !@raw[:term].nil? ? :term : :keyword_term

  def trimmed(name) = (@raw[name].strip if @raw[name].is_a?(String))

  def check_app_id = check_text(:app_id, Review::MAX_APP_ID_LENGTH)

  def check_term
    return errors.add(:term, "cannot be combined with keyword_term") unless @raw[:keyword_term].nil? || @raw[:term].nil?

    check_text(term_name, MAX_TERM_LENGTH)
    errors.add(term_name, "must not be blank") if errors[term_name].empty? && normalized_term.empty?
  end

  def check_text(name, max_length)
    return unless single_value?(name)
    return errors.add(name, "must not be blank") if trimmed(name).empty?

    errors.add(name, "must be at most #{max_length} characters") if trimmed(name).length > max_length
  end

  def check_dates
    %i[start_date end_date].each do |name|
      errors.add(name, "must be a real date in YYYY-MM-DD format") if single_value?(name) && date(name).nil?
    end
    from, to = date(:start_date), date(:end_date)
    errors.add(:end_date, "must be on or after start_date") if from && to && to < from
  end

  def single_value?(name)
    return true if @raw[name].is_a?(String)

    errors.add(name, @raw[name].nil? ? "is required" : "must be a single value")
    false
  end

  def date(name)
    value = @raw[name]
    Date.iso8601(value) if value.is_a?(String) && value.match?(DATE_FORMAT)
  rescue Date::Error
    nil
  end
end
