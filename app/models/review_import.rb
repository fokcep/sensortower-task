require "digest"

# Imports one review snapshot (the raw bytes of the supplied JSON) as the
# active ReviewDataset.
#
# - Identical bytes (same SHA-256 digest) as the active dataset: no change.
# - Different bytes while a dataset is active: refused unless replace: true.
# - The whole file is validated (ReviewSnapshot) before anything is written.
# - The new dataset and its reviews replace the old ones in one transaction.
#   On SQLite, Rails begins it with BEGIN IMMEDIATE, so a competing import waits
#   for the write lock and is rejected cleanly after the busy timeout; in WAL
#   mode readers keep seeing the complete old dataset until the commit.
class ReviewImport
  BATCH_SIZE = 1_000
  # Problems (not rows) listed by the rake task before it summarises the rest.
  MAX_REPORTED_PROBLEMS = 20

  Result = Data.define(:outcome, :digest, :row_count) do
    def changed? = outcome != :unchanged
  end

  class Error < StandardError
    attr_reader :problems

    def initialize(message, problems = [])
      super(message)
      @problems = problems
    end
  end

  def initialize(bytes, replace: false)
    @bytes = bytes
    @replace = replace
    @digest = Digest::SHA256.hexdigest(bytes)
  end

  def call
    active = ReviewDataset.current
    return unchanged(active) if active&.source_digest == @digest

    refuse_replacement!(active)
    write(ReviewSnapshot.parse(@bytes).rows)
  rescue ReviewSnapshot::Invalid => e
    raise Error.new("the file is invalid; nothing was changed", e.problems)
  end

  private

  def write(rows)
    ReviewDataset.transaction { replace_active(rows) }
  rescue ActiveRecord::StatementTimeout
    raise Error, "another import is running (the database is locked); nothing was changed, try again"
  rescue ActiveRecord::ActiveRecordError => e
    raise Error, "database error (#{e.class}); the previous dataset is unchanged"
  end

  # Runs inside the transaction, so the active dataset is read again under the
  # write lock: a competing import may have committed since #call looked.
  def replace_active(rows)
    previous = ReviewDataset.current
    return unchanged(previous) if previous&.source_digest == @digest

    refuse_replacement!(previous)
    dataset = ReviewDataset.create!(source_digest: @digest, row_count: rows.size)
    insert(dataset, rows)
    previous&.destroy!
    dataset.update!(active: true)
    Result.new(outcome: previous ? :replaced : :imported, digest: @digest, row_count: rows.size)
  end

  def insert(dataset, rows)
    # insert_all! embeds the review text directly in the SQL, outside parameter filtering.
    ActiveRecord::Base.logger.silence(Logger::INFO) do
      rows.each_slice(BATCH_SIZE) do |batch|
        # rubocop:disable Rails/SkipsModelValidations -- every row was validated by ReviewSnapshot; DB constraints back it up
        Review.insert_all!(batch.map { |row| row.merge(review_dataset_id: dataset.id) }, returning: false)
        # rubocop:enable Rails/SkipsModelValidations
      end
    end
  end

  def refuse_replacement!(active)
    return if active.nil? || @replace

    raise Error, "a different snapshot is already active (digest #{active.source_digest}); " \
                 "rerun with REPLACE=1 to replace it. Nothing was changed"
  end

  def unchanged(active)
    Result.new(outcome: :unchanged, digest: @digest, row_count: active.row_count)
  end
end
