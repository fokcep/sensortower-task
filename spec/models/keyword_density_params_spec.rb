require "rails_helper"

RSpec.describe KeywordDensityParams do
  let(:valid) { { app_id: " com.roblox.client ", start_date: "2025-01-01", end_date: "2025-03-31", keyword_term: "  Fun Game " } }

  def errors_for(attributes)
    params = described_class.new(**attributes)
    params.validate
    params.errors.to_hash
  end

  it "is valid with an app ID, an inclusive date range and a term" do
    expect(described_class.new(**valid)).to be_valid
  end

  it "trims the app ID and the term but keeps the term's case" do
    params = described_class.new(**valid)
    expect([ params.app_id, params.keyword_term ]).to eq([ "com.roblox.client", "Fun Game" ])
  end

  it "parses the dates into a range" do
    expect(described_class.new(**valid).date_range).to eq(Date.new(2025, 1, 1)..Date.new(2025, 3, 31))
  end

  it "normalizes the term like stored review text" do
    expect(described_class.new(**valid, keyword_term: "IT&#39;S  ＦＵＮ").normalized_term).to eq("it's fun")
  end

  it "accepts the term alias when keyword_term is absent" do
    params = described_class.new(**valid.except(:keyword_term), term: " fun ")
    expect([ params.valid?, params.keyword_term ]).to eq([ true, "fun" ])
  end

  it "accepts a start date equal to the end date" do
    expect(described_class.new(**valid, end_date: "2025-01-01")).to be_valid
  end

  it "reports an error per invalid field" do
    expect(errors_for(start_date: "2025-02-29", end_date: [ "x" ], term: "")).to eq(
      app_id: [ "is required" ], start_date: [ "must be a real date in YYYY-MM-DD format" ],
      end_date: [ "must be a single value" ], term: [ "must not be blank" ]
    )
  end

  it "does not compare dates when one of them is invalid" do
    expect(errors_for(**valid, end_date: "bad")).to eq(end_date: [ "must be a real date in YYYY-MM-DD format" ])
  end
end
