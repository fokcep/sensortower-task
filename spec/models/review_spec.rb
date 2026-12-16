require "rails_helper"

RSpec.describe Review do
  describe "app_id" do
    it "stores a positive integer app ID as a decimal string" do
      expect(create(:review, app_id: 6_448_311_069).reload.app_id).to eq("6448311069")
    end

    it "keeps the case and leading zeros of a string app ID" do
      expect(build(:review, app_id: "com.Example.App").app_id).to eq("com.Example.App")
      expect(build(:review, app_id: "00123").app_id).to eq("00123")
    end

    it "trims surrounding whitespace from a string app ID" do
      expect(build(:review, app_id: "  com.roblox.client \n").app_id).to eq("com.roblox.client")
    end

    it "rejects blank, non-positive, fractional and non-scalar app IDs" do
      [ nil, "", "   ", 0, -5, 1.5, true, [ "x" ] ].each do |value|
        review = build(:review, app_id: value)
        expect(review).not_to be_valid, "expected #{value.inspect} to be rejected"
        expect(review.errors.attribute_names).to eq([ :app_id ])
      end
    end

    it "rejects an app ID longer than 255 characters" do
      expect(build(:review, app_id: "a" * 255)).to be_valid
      expect(build(:review, app_id: "a" * 256)).not_to be_valid
    end
  end

  describe "title and content" do
    it "keeps the original text and stores the normalized text alongside it" do
      review = create(:review, title: "FUN &amp; Games", content: "Ｇｒｅａｔ\n\n  game").reload
      expect([ review.title, review.content ]).to eq([ "FUN &amp; Games", "Ｇｒｅａｔ\n\n  game" ])
      expect([ review.normalized_title, review.normalized_content ]).to eq([ "fun & games", "great game" ])
    end

    it "stores missing or null title and content as empty strings" do
      review = create(:review, title: nil, content: nil).reload
      expect([ review.title, review.content, review.normalized_title, review.normalized_content ]).to all(eq(""))
    end

    it "rejects a title or content that is neither a string nor null" do
      [ { content: 42 }, { title: [ "x" ] }, { content: { "a" => 1 } } ].each do |attributes|
        review = build(:review, **attributes)
        expect(review).not_to be_valid, "expected #{attributes.inspect} to be rejected"
        expect(review.errors.attribute_names).to eq(attributes.keys)
      end
    end

    it "keeps an empty title when only content is given" do
      review = described_class.create!(attributes_for(:review).except(:title).merge(review_dataset: create(:review_dataset)))
      expect([ review.title, review.normalized_title ]).to eq([ "", "" ])
    end
  end

  describe "identical source rows" do
    let(:dataset) { create(:review_dataset) }
    let(:row) { { review_dataset: dataset, app_id: 431_946_152, review_date: "2025-02-01", country: "US", rating: 1, title: "", content: "bug" } }

    it "keeps two identical rows as distinct reviews by source position" do
      described_class.create!(row.merge(source_position: 7))
      described_class.create!(row.merge(source_position: 8))
      expect(dataset.reviews.order(:source_position).pluck(:source_position, :content)).to eq([ [ 7, "bug" ], [ 8, "bug" ] ])
    end

    it "rejects a second review at the same position in the same dataset" do
      described_class.create!(row.merge(source_position: 7))
      expect(described_class.new(row.merge(source_position: 7))).not_to be_valid
      expect { described_class.new(row.merge(source_position: 7)).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same position in a different dataset" do
      described_class.create!(row.merge(source_position: 7))
      expect(described_class.new(row.merge(source_position: 7, review_dataset: create(:review_dataset)))).to be_valid
    end
  end

  describe "required fields" do
    it "is valid with the factory defaults" do
      expect(build(:review)).to be_valid
    end

    it "requires a dataset, a source position and a real calendar date" do
      expect(build(:review, review_dataset: nil)).not_to be_valid
      expect(build(:review, source_position: nil)).not_to be_valid
      expect(build(:review, source_position: -1)).not_to be_valid
      expect(build(:review, review_date: "2025-02-30")).not_to be_valid
    end

    it "uppercases a two-letter country code" do
      expect(build(:review, country: " gb ").country).to eq("GB")
    end

    it "rejects a country that is not two ASCII letters" do
      [ nil, "", "USA", "U1", "ß" ].each do |code|
        review = build(:review, country: code)
        expect(review).not_to be_valid, "expected #{code.inspect} to be rejected"
        expect(review.errors.attribute_names).to eq([ :country ])
      end
    end

    it "accepts integer ratings from 1 through 5 only" do
      expect((1..5).map { |r| build(:review, rating: r) }).to all(be_valid)
      [ nil, 0, 6, 2.5 ].each do |rating|
        review = build(:review, rating: rating)
        expect(review).not_to be_valid
        expect(review.errors.attribute_names).to eq([ :rating ])
      end
    end
  end

  describe "database constraints" do
    def insert_raw(**overrides)
      build(:review, **overrides).save!(validate: false)
    end

    it "rejects a rating outside 1 through 5" do
      expect { insert_raw(rating: 6) }.to raise_error(ActiveRecord::CheckViolation, /reviews_rating_range/)
      expect { insert_raw(rating: 0) }.to raise_error(ActiveRecord::CheckViolation, /reviews_rating_range/)
    end

    it "rejects missing required fields" do
      expect { insert_raw(app_id: nil) }.to raise_error(ActiveRecord::NotNullViolation)
      expect { insert_raw(review_date: nil) }.to raise_error(ActiveRecord::NotNullViolation)
      expect { insert_raw(source_position: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "rejects a country code that is not two uppercase letters" do
      expect { insert_raw(country: "u1") }.to raise_error(ActiveRecord::CheckViolation, /reviews_country_two_uppercase_letters/)
    end

    it "rejects an app ID longer than 255 characters" do
      expect { insert_raw(app_id: "a" * 256) }.to raise_error(ActiveRecord::CheckViolation, /reviews_app_id_length/)
    end

    it "rejects a negative source position" do
      expect { insert_raw(source_position: -1) }.to raise_error(ActiveRecord::CheckViolation, /reviews_source_position_non_negative/)
    end

    it "rejects a review without an existing dataset" do
      expect { insert_raw(review_dataset: nil, review_dataset_id: 999_999) }.to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  describe "querying" do
    let(:active) { create(:review_dataset, active: true) }

    describe ".in_active_dataset" do
      it "returns only reviews of the active dataset" do
        kept = create(:review, review_dataset: active)
        create(:review, review_dataset: create(:review_dataset, active: false))
        expect(described_class.in_active_dataset).to eq([ kept ])
      end
    end

    describe ".for_app_between" do
      it "returns the app's reviews dated within the inclusive range" do
        inside = [ "2025-01-01", "2025-01-31" ].map { |date| create(:review, app_id: "com.a", review_date: date) }
        create(:review, app_id: "com.a", review_date: "2025-02-01")
        create(:review, app_id: "com.b", review_date: "2025-01-15")
        expect(described_class.for_app_between("com.a", Date.new(2025, 1, 1)..Date.new(2025, 1, 31))).to match_array(inside)
      end
    end

    describe ".keyword_counts" do
      it "returns the total and the number of reviews whose title or content contains the normalized term" do
        create(:review, title: "Fun game", content: "fun game")
        create(:review, title: "", content: "funny gameplay")
        create(:review, title: "fun", content: "game")
        expect(described_class.keyword_counts("fun game")).to eq([ 3, 1 ])
      end

      it "returns zero counts for an empty relation" do
        expect(described_class.none.keyword_counts("fun")).to eq([ 0, 0 ])
      end
    end
  end
end
