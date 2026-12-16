require "rails_helper"

# The supplied reviews.json is not in the repository, so these examples run
# only when REVIEWS_JSON points at it, e.g.
#   REVIEWS_JSON=~/Downloads/reviews.json COVERAGE=false bin/rspec spec/requests/keyword_densities_verified_examples_spec.rb
# They check the "Verified examples" table of TICKET_PROMPTS.md end to end.
RSpec.describe "GET /api/v1/keyword-density on the supplied data", if: ENV["REVIEWS_JSON"].present? do
  before { ReviewImport.new(File.binread(File.expand_path(ENV.fetch("REVIEWS_JSON")))).call }

  [
    { app_id: "com.roblox.client", term: "fun game", expected: [ 232, 5, 2.1552 ] },
    { app_id: "com.roblox.client", term: "bug", expected: [ 232, 18, 7.7586 ] },
    { app_id: "com.duolingo", term: "ads", expected: [ 126, 17, 13.4921 ] },
    { app_id: "431946152", term: "bug", expected: [ 251, 11, 4.3825 ] },
    { app_id: "com.snapchat.android", term: "update", expected: [ 21, 3, 14.2857 ] }
  ].each do |example|
    total, matching, density = example[:expected]
    it "finds #{matching} of #{total} reviews (#{density}%) for #{example[:term].inspect} in #{example[:app_id]}, Q1 2025" do
      get "/api/v1/keyword-density",
          params: { app_id: example[:app_id], start_date: "2025-01-01", end_date: "2025-03-31", keyword_term: example[:term] }
      expect(response.parsed_body.values_at("total_reviews", "matching_reviews", "density_percent")).to eq(example[:expected])
    end
  end

  it "gives the documented Wilson interval for the Roblox example: 0.924% to 4.945%" do
    get "/api/v1/keyword-density",
        params: { app_id: "com.roblox.client", start_date: "2025-01-01", end_date: "2025-03-31", keyword_term: "fun game" }
    expect(response.parsed_body["confidence_interval"].values_at("lower_percent", "upper_percent")).to eq([ 0.924, 4.945 ])
  end
end
