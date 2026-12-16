require "rails_helper"

RSpec.describe "GET /api/v1/keyword-density" do
  let(:active_dataset) { create(:review_dataset, active: true) }
  let(:valid_params) { { app_id: "com.roblox.client", start_date: "2025-01-01", end_date: "2025-03-31", keyword_term: "fun game" } }

  def add_review(content:, date: "2025-02-01", dataset: active_dataset, **attributes)
    create(:review, { review_dataset: dataset, app_id: "com.roblox.client", review_date: date, title: "", content: content }.merge(attributes))
  end

  def get_density(params) = get("/api/v1/keyword-density", params: params)

  def json = response.parsed_body

  def sql_statements
    statements = []
    callback = lambda do |*, payload|
      next if %w[SCHEMA TRANSACTION].include?(payload[:name])
      next if payload[:sql].match?(/\A\s*(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i)

      statements << payload[:sql]
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    statements
  end

  describe "a valid request" do
    before do
      add_review(content: "A really fun game!")
      add_review(content: "Not fun. Not a game.")
      add_review(content: "Boring")
    end

    it "returns the request fields, the counts and the density" do
      get_density(valid_params.merge(keyword_term: "  Fun Game  "))
      expect(response).to have_http_status(:ok)
      expect(json).to eq(
        "app_id" => "com.roblox.client", "start_date" => "2025-01-01", "end_date" => "2025-03-31",
        "keyword_term" => "Fun Game", "total_reviews" => 3, "matching_reviews" => 1, "density_percent" => 33.3333,
        "confidence_interval" => { "method" => "wilson", "level" => 0.95, "lower_percent" => 6.1492, "upper_percent" => 79.234 }
      )
    end

    it "accepts term as an alias for keyword_term" do
      get_density(valid_params.except(:keyword_term).merge(term: "fun game"))
      expect(response).to have_http_status(:ok)
      expect(json.values_at("keyword_term", "matching_reviews")).to eq([ "fun game", 1 ])
    end

    it "computes the counts with a single SQL query" do
      statements = sql_statements { get_density(valid_params) }
      expect(statements.size).to eq(1)
    end

    it "passes the term to the database as a bind parameter, not as SQL text" do
      statements = sql_statements { get_density(valid_params.merge(keyword_term: "zzq'term")) }
      expect(response).to have_http_status(:ok)
      expect(statements.size).to eq(1)
      expect(statements.first).not_to include("zzq")
    end
  end

  describe "counting matches" do
    it "counts a review once when the term repeats or appears in both title and content" do
      add_review(title: "Fun game", content: "fun game, fun game, FUN GAME")
      add_review(content: "nothing here")
      get_density(valid_params)
      expect(json.values_at("total_reviews", "matching_reviews", "density_percent")).to eq([ 2, 1, 50.0 ])
    end

    it "does not match across the boundary between title and content" do
      add_review(title: "So much fun", content: "game over")
      get_density(valid_params)
      expect(json["matching_reviews"]).to eq(0)
    end

    it "matches literal substrings without word boundaries" do
      add_review(content: "funny gamers")
      add_review(content: "fun gameplay")
      get_density(valid_params.merge(keyword_term: "fun game"))
      expect(json["matching_reviews"]).to eq(1)
    end

    it "treats percent signs, underscores and quotes as literal text" do
      add_review(content: "100% fun")
      add_review(content: "100 fun")
      add_review(content: "snake_case and it's")
      matches = %w[100% e_c it's %].map do |term|
        get_density(valid_params.merge(keyword_term: term))
        json["matching_reviews"]
      end
      expect(matches).to eq([ 1, 1, 1, 1 ])
    end

    it "normalizes the term the same way as the stored text" do
      add_review(title: "IT&#39;S ＦＵＮ", content: "Straße")
      expectations = { "it's fun" => 1, "STRASSE" => 1, "it&#39;s" => 1, "fun  game" => 0 }
      results = expectations.keys.to_h do |term|
        get_density(valid_params.merge(keyword_term: term))
        [ term, json["matching_reviews"] ]
      end
      expect(results).to eq(expectations)
    end

    it "includes both boundary dates and excludes other dates, apps and inactive datasets" do
      add_review(content: "fun game", date: "2025-01-01")
      add_review(content: "fun game", date: "2025-03-31")
      add_review(content: "fun game", date: "2024-12-31")
      add_review(content: "fun game", date: "2025-04-01")
      add_review(content: "fun game", app_id: "com.other.app")
      add_review(content: "fun game", dataset: create(:review_dataset, active: false))
      get_density(valid_params)
      expect(json.values_at("total_reviews", "matching_reviews")).to eq([ 2, 2 ])
    end

    it "counts identical reviews separately" do
      2.times { add_review(content: "fun game") }
      get_density(valid_params)
      expect(json.values_at("total_reviews", "matching_reviews")).to eq([ 2, 2 ])
    end
  end

  describe "empty results" do
    it "returns zero counts and a null density when the range has no reviews" do
      add_review(content: "fun game", date: "2025-06-01")
      get_density(valid_params)
      expect(response).to have_http_status(:ok)
      expect(json.values_at("total_reviews", "matching_reviews", "density_percent")).to eq([ 0, 0, nil ])
      expect(json).to have_key("confidence_interval")
      expect(json["confidence_interval"]).to be_nil
    end

    it "returns 0.0 when the range has reviews but none match" do
      add_review(content: "boring")
      get_density(valid_params)
      expect(json.values_at("total_reviews", "matching_reviews", "density_percent")).to eq([ 1, 0, 0.0 ])
      expect(json["confidence_interval"].values_at("lower_percent", "upper_percent")).to eq([ 0.0, 79.3451 ])
    end

    it "returns zero counts when nothing has been imported" do
      get_density(valid_params)
      expect(response).to have_http_status(:ok)
      expect(json.values_at("total_reviews", "matching_reviews", "density_percent")).to eq([ 0, 0, nil ])
    end
  end

  it "reproduces the arithmetic of the Roblox example: 5 of 232 is 2.1552 percent" do
    5.times { add_review(content: "such a fun game") }
    227.times { add_review(content: "meh") }
    get_density(valid_params)
    expect(json.values_at("total_reviews", "matching_reviews", "density_percent")).to eq([ 232, 5, 2.1552 ])
    expect(json["confidence_interval"]).to eq("method" => "wilson", "level" => 0.95, "lower_percent" => 0.924, "upper_percent" => 4.945)
  end

  describe "invalid requests" do
    def expect_bad_request(params, errors)
      get_density(params)
      expect(response).to have_http_status(:bad_request)
      expect(json).to eq("errors" => errors)
    end

    it "rejects missing parameters with an error per field" do
      expect_bad_request({}, "app_id" => [ "is required" ], "start_date" => [ "is required" ],
                             "end_date" => [ "is required" ], "keyword_term" => [ "is required" ])
    end

    it "rejects blank values" do
      expect_bad_request(valid_params.merge(app_id: "  ", keyword_term: ""),
                         "app_id" => [ "must not be blank" ], "keyword_term" => [ "must not be blank" ])
    end

    it "rejects a request that sends both keyword_term and term" do
      expect_bad_request(valid_params.merge(term: "fun"), "term" => [ "cannot be combined with keyword_term" ])
    end

    it "reports errors for the alias under its own name" do
      expect_bad_request(valid_params.except(:keyword_term).merge(term: "x" * 201), "term" => [ "must be at most 200 characters" ])
    end

    it "rejects dates that are not real YYYY-MM-DD dates" do
      %w[2025-02-30 2025/01/01 20250101 2025-1-1 tomorrow].each do |date|
        expect_bad_request(valid_params.merge(start_date: date), "start_date" => [ "must be a real date in YYYY-MM-DD format" ])
      end
    end

    it "rejects an end date before the start date" do
      expect_bad_request(valid_params.merge(start_date: "2025-03-31", end_date: "2025-01-01"),
                         "end_date" => [ "must be on or after start_date" ])
    end

    it "rejects array and object values" do
      expect_bad_request(valid_params.merge(app_id: [ "a", "b" ]), "app_id" => [ "must be a single value" ])
      expect_bad_request(valid_params.merge(keyword_term: { "a" => "b" }), "keyword_term" => [ "must be a single value" ])
    end

    it "rejects an app ID over 255 characters and a term over 200 characters, after trimming" do
      expect_bad_request(valid_params.merge(app_id: "a" * 256, keyword_term: "b" * 201),
                         "app_id" => [ "must be at most 255 characters" ], "keyword_term" => [ "must be at most 200 characters" ])
    end

    it "accepts an app ID of 255 and a term of 200 characters, with surrounding spaces" do
      get_density(valid_params.merge(app_id: " #{"a" * 255} ", keyword_term: " #{"b" * 200} "))
      expect(response).to have_http_status(:ok)
    end

    it "rejects a term that is empty after normalization" do
      expect_bad_request(valid_params.merge(keyword_term: "&#32;"), "keyword_term" => [ "must not be blank" ])
    end
  end
end
