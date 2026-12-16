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

  describe "#confidence_interval" do
    it "is the 95% Wilson interval of the matching share" do
      expect(described_class.new(total_reviews: 232, matching_reviews: 5).confidence_interval)
        .to eq(method: "wilson", level: 0.95, lower_percent: 0.924, upper_percent: 4.945)
    end

    it "is nil when there are no reviews" do
      expect(described_class.new(total_reviews: 0, matching_reviews: 0).confidence_interval).to be_nil
    end
  end
end
