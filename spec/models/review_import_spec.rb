require "rails_helper"

RSpec.describe ReviewImport do
  def fixture(name) = file_fixture("reviews/#{name}").binread

  def import(name, replace: false) = described_class.new(fixture(name), replace: replace).call

  let(:valid_digest) { Digest::SHA256.hexdigest(fixture("valid.json")) }

  def snapshot_state
    { datasets: ReviewDataset.pluck(:id, :source_digest, :active, :updated_at), reviews: Review.order(:id).pluck(:id, :review_dataset_id, :content) }
  end

  describe "a first import" do
    it "stores every source row in a new active dataset" do
      import("valid.json")
      dataset = ReviewDataset.sole
      expect(dataset.slice(:source_digest, :row_count, :active)).to eq("source_digest" => valid_digest, "row_count" => 5, "active" => true)
      expect(dataset.reviews.order(:source_position).pluck(:source_position, :app_id)).to eq(
        [ [ 0, "com.example.app" ], [ 1, "431946152" ], [ 2, "431946152" ], [ 3, "com.example.app" ], [ 4, "com.example.app" ] ]
      )
    end

    it "stores the normalized matching text alongside the original" do
      import("valid.json")
      expect(Review.find_by!(source_position: 0).slice(:title, :normalized_title)).to eq("title" => "Fun &amp; Games", "normalized_title" => "fun & games")
    end

    it "keeps review text out of SQL logs while preserving logging for other queries" do
      output = StringIO.new
      allow(ActiveRecord::Base).to receive(:logger).and_return(ActiveSupport::Logger.new(output))

      import("valid.json")
      expect(Review.count).to eq(5)
      expect(output.string).to include("COUNT(")
      expect(output.string.downcase).not_to match(/fun &amp; games|fun & games|too many bugs/)
    end

    it "reports the outcome, digest and row count" do
      result = import("valid.json")
      expect([ result.outcome, result.digest, result.row_count, result.changed? ]).to eq([ :imported, valid_digest, 5, true ])
    end
  end

  describe "importing the same bytes again" do
    it "changes nothing and reports the existing dataset" do
      import("valid.json")
      before = snapshot_state
      result = import("valid.json")
      expect([ result.outcome, result.digest, result.row_count, result.changed? ]).to eq([ :unchanged, valid_digest, 5, false ])
      expect(snapshot_state).to eq(before)
    end

    it "is a no-op even when REPLACE is requested" do
      import("valid.json")
      expect { import("valid.json", replace: true) }.not_to(change { snapshot_state })
    end
  end

  describe "importing different bytes while a dataset is active" do
    before { import("valid.json") }

    it "fails without REPLACE and leaves the data unchanged" do
      before = snapshot_state
      expect { import("valid_other.json") }.to raise_error(ReviewImport::Error, /REPLACE=1/)
      expect(snapshot_state).to eq(before)
    end

    it "treats a whitespace-only change as a different snapshot" do
      changed = described_class.new("#{fixture("valid.json")}\n")
      expect { changed.call }.to raise_error(ReviewImport::Error, /REPLACE=1/)
    end

    it "replaces the dataset and its reviews when REPLACE is requested" do
      result = import("valid_other.json", replace: true)
      expect([ result.outcome, result.row_count ]).to eq([ :replaced, 2 ])
      expect(ReviewDataset.sole.source_digest).to eq(Digest::SHA256.hexdigest(fixture("valid_other.json")))
      expect(Review.pluck(:app_id).uniq).to eq([ "com.other.app" ])
    end

    it "keeps the previous dataset when the replacement file is invalid" do
      before = snapshot_state
      expect { import("invalid_rows.json", replace: true) }.to raise_error(ReviewImport::Error) { |e|
        expect(e.problems).to include("reviews[2]: must be an object")
      }
      expect(snapshot_state).to eq(before)
    end

    it "keeps the previous dataset when the database fails part-way through the insert" do
      stub_const("ReviewImport::BATCH_SIZE", 1)
      calls = 0
      allow(Review).to receive(:insert_all!).and_wrap_original do |original, *args, **kwargs|
        calls += 1
        raise ActiveRecord::StatementInvalid, "disk I/O error" if calls == 2
        original.call(*args, **kwargs)
      end
      before = snapshot_state
      expect { import("valid_other.json", replace: true) }.to raise_error(ReviewImport::Error, /database error.*unchanged/)
      expect(snapshot_state).to eq(before)
    end
  end

  describe "when another import commits between the first check and the write lock" do
    # The first lookup (outside the transaction) sees no active dataset; the
    # second (under the write lock) sees what the other import committed.
    def hide_active_dataset_from_first_lookup
      lookups = 0
      allow(ReviewDataset).to receive(:current).and_wrap_original do |original|
        lookups += 1
        lookups == 1 ? nil : original.call
      end
    end

    it "reports unchanged when the other import committed the same bytes" do
      import("valid.json")
      hide_active_dataset_from_first_lookup
      before = snapshot_state
      expect(import("valid.json").outcome).to eq(:unchanged)
      expect(snapshot_state).to eq(before)
    end

    it "refuses without REPLACE when the other import committed different bytes" do
      import("valid_other.json")
      hide_active_dataset_from_first_lookup
      before = snapshot_state
      expect { import("valid.json") }.to raise_error(ReviewImport::Error, /REPLACE=1/)
      expect(snapshot_state).to eq(before)
    end
  end

  it "rejects malformed JSON without writing anything" do
    expect { import("malformed.json") }.to raise_error(ReviewImport::Error) { |e| expect(e.problems).to eq([ "file is not valid JSON" ]) }
    expect(ReviewDataset.count).to eq(0)
  end

  describe "a competing import" do
    self.use_transactional_tests = false

    let(:writer) { SQLite3::Database.new(ActiveRecord::Base.connection_db_config.database) }

    def busy_timeout=(milliseconds)
      ActiveRecord::Base.connection.raw_connection.busy_handler_timeout = milliseconds
    end

    # Keep the test fast: wait 100 ms for the lock instead of the configured 5 s.
    before { self.busy_timeout = 100 }

    after do
      writer.close unless writer.closed?
      # The adapter may have replaced the raw connection after the busy error.
      self.busy_timeout = ActiveRecord::Base.connection_db_config.configuration_hash.fetch(:timeout)
      Review.delete_all
      ReviewDataset.delete_all
    end

    it "is rejected cleanly while another import holds the write lock, leaving the active dataset intact" do
      import("valid.json")
      before = snapshot_state
      writer.execute("BEGIN IMMEDIATE")
      expect { import("valid_other.json", replace: true) }.to raise_error(ReviewImport::Error, /another import/)
      writer.rollback
      expect(snapshot_state).to eq(before)
    end
  end
end
