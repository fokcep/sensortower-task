require "rails_helper"

RSpec.describe KeywordDensity do
  def density(total, matching) = described_class.new(total_reviews: total, matching_reviews: matching).density_percent

  it "is the matching share of reviews as a percentage rounded to four decimals" do
    expect([ density(232, 5), density(3, 2), density(4, 1) ]).to eq([ 2.1552, 66.6667, 25.0 ])
  end

  it "is 0.0 when no review matches" do
    expect(density(10, 0)).to eq(0.0)
  end

  it "is nil when there are no reviews" do
    expect(density(0, 0)).to be_nil
  end

  it "is 100.0 when every review matches" do
    expect(density(7, 7)).to eq(100.0)
  end
end
