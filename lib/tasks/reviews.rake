namespace :reviews do
  desc "Import a review snapshot: FILE=reviews.json [REPLACE=1] (identical file: no change)"
  task import: :environment do
    path = ENV["FILE"]
    abort "Usage: FILE=reviews.json bin/rails reviews:import [REPLACE=1]" if path.blank?
    abort "File not found: #{path}" unless File.file?(path)

    result = ReviewImport.new(File.binread(path), replace: ENV["REPLACE"] == "1").call
    puts "outcome: #{result.outcome}", "digest: #{result.digest}", "rows: #{result.row_count}",
         "changed: #{result.changed? ? "yes" : "no"}"
  rescue ReviewImport::Error => e
    shown = ReviewImport::MAX_REPORTED_PROBLEMS
    warn "Import failed: #{e.message}"
    e.problems.first(shown).each { |problem| warn "  #{problem}" }
    warn "  ... and #{e.problems.size - shown} more" if e.problems.size > shown
    exit 1
  end
end
