# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_16_120556) do
  create_table "review_datasets", force: :cascade do |t|
    t.string "source_digest", limit: 64, null: false
    t.integer "row_count", null: false
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_review_datasets_on_single_active", unique: true, where: "active"
    t.check_constraint "length(source_digest) = 64 AND source_digest NOT GLOB '*[^0-9a-f]*'", name: "review_datasets_source_digest_format"
    t.check_constraint "row_count >= 0", name: "review_datasets_row_count_non_negative"
  end

  create_table "reviews", force: :cascade do |t|
    t.integer "review_dataset_id", null: false
    t.integer "source_position", null: false
    t.string "app_id", limit: 255, null: false
    t.date "review_date", null: false
    t.string "country", limit: 2, null: false
    t.integer "rating", null: false
    t.text "title", default: "", null: false
    t.text "content", default: "", null: false
    t.text "normalized_title", default: "", null: false
    t.text "normalized_content", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["review_dataset_id", "app_id", "review_date"], name: "index_reviews_on_review_dataset_id_and_app_id_and_review_date"
    t.index ["review_dataset_id", "source_position"], name: "index_reviews_on_review_dataset_id_and_source_position", unique: true
    t.check_constraint "country GLOB '[A-Z][A-Z]'", name: "reviews_country_two_uppercase_letters"
    t.check_constraint "length(app_id) BETWEEN 1 AND 255", name: "reviews_app_id_length"
    t.check_constraint "rating BETWEEN 1 AND 5", name: "reviews_rating_range"
    t.check_constraint "source_position >= 0", name: "reviews_source_position_non_negative"
  end

  add_foreign_key "reviews", "review_datasets"
end
