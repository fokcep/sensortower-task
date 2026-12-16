require "rails_helper"

# Executable architecture rules. These encode docs/ARCHITECTURE.md so that a
# violation (by a human or an AI agent) fails the suite instead of relying on
# someone noticing in review.
RSpec.describe "Architecture conventions" do
  let(:app) { Rails.root.join("app") }

  def ruby_like_files(dir)
    Dir[dir.join("**/*.{rb,erb}")].map { |f| Pathname.new(f) }
  end

  def model_files(app)
    ruby_like_files(app.join("models")).reject do |f|
      f.basename.to_s == "application_record.rb" || f.to_s.include?("/concerns/")
    end
  end

  it "views never query the database" do
    offenders = ruby_like_files(app.join("views")).select do |file|
      file.read.match?(/\b(where|find_by|order|includes|joins|[A-Z][A-Za-z]+\.all|\.count\b)\(/)
    end
    expect(offenders).to be_empty, "Move queries into the controller or model:\n#{offenders.join("\n")}"
  end

  it "controllers do not build queries beyond scopes and find" do
    offenders = ruby_like_files(app.join("controllers")).select do |file|
      file.read.match?(/\.(where|joins|includes|group|having)\(/)
    end
    expect(offenders).to be_empty, "Wrap the query in a named scope on the model:\n#{offenders.join("\n")}"
  end

  it "controllers use strong parameters for mass assignment" do
    offenders = ruby_like_files(app.join("controllers")).select do |file|
      src = file.read
      src.match?(/\.(new|create|update)\(params\[/) || src.match?(/params\.permit!/)
    end
    expect(offenders).to be_empty, "Use params.expect / params.require(...).permit(...):\n#{offenders.join("\n")}"
  end

  it "every model has a spec" do
    missing = model_files(app).reject do |model|
      Rails.root.join("spec/models", "#{model.basename(".rb")}_spec.rb").exist?
    end
    expect(missing).to be_empty, "Add spec/models/<name>_spec.rb for:\n#{missing.join("\n")}"
  end

  it "every controller has a request spec" do
    missing = ruby_like_files(app.join("controllers")).reject do |controller|
      next true if controller.basename.to_s == "application_controller.rb"
      name = controller.basename(".rb").to_s.delete_suffix("_controller")
      Rails.root.join("spec/requests", "#{name}_spec.rb").exist?
    end
    expect(missing).to be_empty, "Add spec/requests/<name>_spec.rb for:\n#{missing.join("\n")}"
  end

  it "has no raw SQL string interpolation" do
    offenders = ruby_like_files(app).select do |file|
      file.read.match?(/(where|order|select|joins|having)\("[^"]*#\{/)
    end
    expect(offenders).to be_empty, "Use bind parameters or hash conditions:\n#{offenders.join("\n")}"
  end

  it "has no secrets committed in source" do
    offenders = Dir[Rails.root.join("{app,config,lib}/**/*.{rb,yml,erb}")].select do |path|
      next false if path.end_with?("credentials.yml.enc")
      File.read(path).match?(/(api[_-]?key|secret[_-]?key|password)\s*[:=]\s*["'][A-Za-z0-9]{12,}/i)
    end
    expect(offenders).to be_empty, "Move secrets to credentials or ENV:\n#{offenders.join("\n")}"
  end
end
