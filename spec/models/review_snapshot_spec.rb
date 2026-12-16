require "rails_helper"

RSpec.describe ReviewSnapshot do
  def fixture(name) = file_fixture("reviews/#{name}").binread

  def parse_rows(*rows) = described_class.parse(JSON.generate("reviews" => rows)).rows

  def problems_for(*rows)
    described_class.parse(JSON.generate("reviews" => rows))
    raise "expected the snapshot to be rejected"
  rescue ReviewSnapshot::Invalid => e
    e.problems
  end

  let(:row) { { "app_id" => "com.example.app", "date" => "2025-01-01", "country" => "US", "rating" => 5, "title" => "t", "content" => "c" } }

  describe "a valid file" do
    let(:rows) { described_class.parse(fixture("valid.json")).rows }

    it "returns one row per source row, in source order, with its position" do
      expect(rows.pluck(:source_position)).to eq([ 0, 1, 2, 3, 4 ])
    end

    it "keeps identical source rows as separate rows" do
      expect(rows[1].except(:source_position)).to eq(rows[2].except(:source_position))
    end

    it "stores integer app IDs as decimal strings and trims string IDs" do
      expect(rows.pluck(:app_id)).to eq([ "com.example.app", "431946152", "431946152", "com.example.app", "com.example.app" ])
    end

    it "uppercases country codes and parses dates" do
      expect(rows.first.slice(:country, :review_date, :rating)).to eq(country: "US", review_date: Date.new(2025, 1, 1), rating: 5)
    end

    it "keeps the original text and adds the normalized matching text" do
      expect(rows.first.slice(:title, :content, :normalized_title, :normalized_content))
        .to eq(title: "Fun &amp; Games", content: "A  FUN game", normalized_title: "fun & games", normalized_content: "a fun game")
    end

    it "treats a null or missing title as an empty string" do
      expect(rows.values_at(3, 4).map { |r| r.values_at(:title, :normalized_title) }).to eq([ [ "", "" ], [ "", "" ] ])
    end
  end

  it "rejects an empty reviews array, so a replacement can never empty the dataset" do
    expect { parse_rows }
      .to raise_error(ReviewSnapshot::Invalid) { |error| expect(error.problems).to eq([ "reviews array must contain at least one review" ]) }
  end

  describe "invalid input" do
    it "rejects malformed JSON without echoing the file content" do
      expect { described_class.parse(fixture("malformed.json")) }.to raise_error(ReviewSnapshot::Invalid) { |error|
        expect(error.problems).to eq([ "file is not valid JSON" ])
      }
    end

    it "rejects bytes that are not valid UTF-8" do
      expect { described_class.parse("{\"reviews\": [\"\xFF\"]}".b) }
        .to raise_error(ReviewSnapshot::Invalid) { |error| expect(error.problems).to eq([ "file is not valid UTF-8" ]) }
    end

    it "requires a top-level object with a reviews array" do
      [ "[]", "{}", '{"reviews": {}}', '"reviews"' ].each do |json|
        expect { described_class.parse(json) }
          .to raise_error(ReviewSnapshot::Invalid) { |error| expect(error.problems).to eq([ "top level must be an object with a reviews array" ]) }
      end
    end

    it "reports every invalid row by position and reason without the review text" do
      expect { described_class.parse(fixture("invalid_rows.json")) }.to raise_error(ReviewSnapshot::Invalid) { |error|
        expect(error.problems).to eq([
          "reviews[1].app_id: must be a positive integer or a non-blank string of at most 255 characters",
          "reviews[1].date: must be a real calendar date in YYYY-MM-DD format",
          "reviews[1].country: must be a two-letter country code",
          "reviews[1].rating: must be an integer from 1 to 5",
          "reviews[1].title: must be a string or null",
          "reviews[2]: must be an object",
          "reviews[3].rating: must be an integer from 1 to 5",
          "reviews[3].content: must be a string or null"
        ])
        expect(error.problems.join).not_to include("PRIVATE-REVIEW-BODY")
      }
    end

    it "rejects invalid app IDs" do
      [ nil, 0, -1, 1.5, true, "", "   ", "a" * 256 ].each do |app_id|
        expect(problems_for(row.merge("app_id" => app_id))).to eq([ "reviews[0].app_id: must be a positive integer or a non-blank string of at most 255 characters" ])
      end
    end

    it "rejects dates that are not real YYYY-MM-DD calendar dates" do
      [ nil, "2025-02-30", "2025-13-01", "2025/01/01", "20250101", "2025-W01-1", 20_250_101 ].each do |date|
        expect(problems_for(row.merge("date" => date))).to eq([ "reviews[0].date: must be a real calendar date in YYYY-MM-DD format" ])
      end
    end

    it "rejects country codes that are not two letters" do
      [ nil, "", "U", "USA", "U1", " US" ].each do |country|
        expect(problems_for(row.merge("country" => country))).to eq([ "reviews[0].country: must be a two-letter country code" ])
      end
    end

    it "rejects ratings that are not integers from 1 to 5" do
      [ nil, 0, 6, 4.0, "5", true ].each do |rating|
        expect(problems_for(row.merge("rating" => rating))).to eq([ "reviews[0].rating: must be an integer from 1 to 5" ])
      end
    end

    it "rejects title or content values that are neither strings nor null" do
      expect(problems_for(row.merge("title" => 1, "content" => { "a" => 1 })))
        .to eq([ "reviews[0].title: must be a string or null", "reviews[0].content: must be a string or null" ])
    end
  end
end
