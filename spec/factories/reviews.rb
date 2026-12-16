FactoryBot.define do
  factory :review do
    review_dataset
    sequence(:source_position) { |n| n }
    app_id { "com.example.app" }
    review_date { Date.new(2025, 1, 1) }
    country { "US" }
    rating { 5 }
    title { "Great app" }
    content { "Works well" }
  end
end
