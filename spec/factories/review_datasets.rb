FactoryBot.define do
  factory :review_dataset do
    sequence(:source_digest) { |n| Digest::SHA256.hexdigest("dataset-#{n}") }
    row_count { 0 }
    active { false }
  end
end
