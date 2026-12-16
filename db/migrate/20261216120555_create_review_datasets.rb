class CreateReviewDatasets < ActiveRecord::Migration[8.1]
  def change
    create_table :review_datasets do |t|
      t.string :source_digest, limit: 64, null: false
      t.integer :row_count, null: false
      t.boolean :active, null: false, default: false
      t.timestamps
    end

    add_index :review_datasets, :active, unique: true, where: "active", name: "index_review_datasets_on_single_active"
    add_check_constraint :review_datasets, "length(source_digest) = 64 AND source_digest NOT GLOB '*[^0-9a-f]*'",
                         name: "review_datasets_source_digest_format"
    add_check_constraint :review_datasets, "row_count >= 0", name: "review_datasets_row_count_non_negative"
  end
end
