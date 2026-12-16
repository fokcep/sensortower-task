# One imported snapshot of the source JSON, identified by the SHA-256 digest
# of the original file bytes. At most one dataset is active at a time.
class ReviewDataset < ApplicationRecord
  DIGEST_FORMAT = /\A[0-9a-f]{64}\z/

  has_many :reviews, dependent: :delete_all

  validates :source_digest, format: { with: DIGEST_FORMAT }
  validates :row_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :active, inclusion: { in: [ true, false ] }
  validates :active, uniqueness: true, if: :active?

  # The dataset that imports replace and queries read; nil before the first import.
  def self.current = find_by(active: true)
end
