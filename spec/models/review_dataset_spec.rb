require "rails_helper"

RSpec.describe ReviewDataset do
  it "is valid with a SHA-256 hex digest and a row count" do
    expect(build(:review_dataset, source_digest: "a" * 64, row_count: 10_000)).to be_valid
  end

  it "rejects a digest that is not 64 lowercase hex characters" do
    [ nil, "abc", "A" * 64, "g" * 64 ].each do |digest|
      dataset = build(:review_dataset, source_digest: digest)
      expect(dataset).not_to be_valid
      expect(dataset.errors.attribute_names).to eq([ :source_digest ])
    end
  end

  it "requires the active flag to be true or false" do
    dataset = build(:review_dataset, active: nil)
    expect(dataset).not_to be_valid
    expect(dataset.errors.attribute_names).to include(:active)
  end

  it "rejects a missing or negative row count" do
    expect(build(:review_dataset, row_count: nil)).not_to be_valid
    expect(build(:review_dataset, row_count: -1)).not_to be_valid
  end

  it "allows only one active dataset" do
    create(:review_dataset, active: true)
    expect(build(:review_dataset, active: true)).not_to be_valid
    expect(build(:review_dataset, active: false)).to be_valid
  end

  describe ".current" do
    it "returns the active dataset" do
      create(:review_dataset, active: false)
      active = create(:review_dataset, active: true)
      expect(described_class.current).to eq(active)
    end

    it "returns nil when no dataset is active" do
      create(:review_dataset, active: false)
      expect(described_class.current).to be_nil
    end
  end

  it "enforces a single active dataset in the database" do
    create(:review_dataset, active: true)
    expect { build(:review_dataset, active: true).save!(validate: false) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe "database constraints" do
    def insert_raw(**overrides)
      build(:review_dataset, **overrides).save!(validate: false)
    end

    it "rejects a digest of the wrong length" do
      expect { insert_raw(source_digest: "abc") }
        .to raise_error(ActiveRecord::CheckViolation, /review_datasets_source_digest_format/)
    end

    it "rejects a 64-character digest that is not lowercase hex" do
      expect { insert_raw(source_digest: "G" * 64) }
        .to raise_error(ActiveRecord::CheckViolation, /review_datasets_source_digest_format/)
    end

    it "rejects a negative row count" do
      expect { insert_raw(row_count: -1) }
        .to raise_error(ActiveRecord::CheckViolation, /review_datasets_row_count_non_negative/)
    end

    it "rejects a missing digest or row count" do
      expect { insert_raw(source_digest: nil) }.to raise_error(ActiveRecord::NotNullViolation)
      expect { insert_raw(row_count: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  it "deletes its reviews when it is destroyed" do
    dataset = create(:review_dataset)
    create_list(:review, 2, review_dataset: dataset)
    expect { dataset.destroy }.to change(Review, :count).by(-2)
  end
end
