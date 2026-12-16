class CreateReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :reviews do |t|
      t.references :review_dataset, null: false, foreign_key: true, index: false
      t.integer :source_position, null: false
      t.string :app_id, limit: 255, null: false
      t.date :review_date, null: false
      t.string :country, limit: 2, null: false
      t.integer :rating, null: false
      t.text :title, null: false, default: ""
      t.text :content, null: false, default: ""
      t.text :normalized_title, null: false, default: ""
      t.text :normalized_content, null: false, default: ""
      t.timestamps
    end

    add_index :reviews, [ :review_dataset_id, :source_position ], unique: true
    add_index :reviews, [ :review_dataset_id, :app_id, :review_date ]
    add_check_constraint :reviews, "source_position >= 0", name: "reviews_source_position_non_negative"
    add_check_constraint :reviews, "length(app_id) BETWEEN 1 AND 255", name: "reviews_app_id_length"
    add_check_constraint :reviews, "country GLOB '[A-Z][A-Z]'", name: "reviews_country_two_uppercase_letters"
    add_check_constraint :reviews, "rating BETWEEN 1 AND 5", name: "reviews_rating_range"
  end
end
