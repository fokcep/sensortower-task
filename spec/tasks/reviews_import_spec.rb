require "rails_helper"
require "rake"

RSpec.describe "reviews:import", type: :task do
  before { Rails.application.load_tasks unless Rake::Task.task_defined?("reviews:import") }

  let(:task) { Rake::Task["reviews:import"] }

  after { task.reenable }

  def run_task(file:, replace: nil)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("FILE").and_return(file)
    allow(ENV).to receive(:[]).with("REPLACE").and_return(replace)
    task.invoke
  end

  def fixture_path(name) = file_fixture("reviews/#{name}").to_s

  def exit_status
    yield
    nil
  rescue SystemExit => e
    e.status
  end

  it "imports a valid file and prints the outcome, digest and row count" do
    digest = Digest::SHA256.file(fixture_path("valid.json")).hexdigest
    expect { run_task(file: fixture_path("valid.json")) }
      .to output("outcome: imported\ndigest: #{digest}\nrows: 5\nchanged: yes\n").to_stdout
    expect(Review.count).to eq(5)
  end

  it "reports an unchanged dataset when the same file is imported again" do
    expect { run_task(file: fixture_path("valid.json")) }.to output(/outcome: imported/).to_stdout
    task.reenable
    expect { run_task(file: fixture_path("valid.json")) }.to output(/outcome: unchanged\n.*changed: no/m).to_stdout
  end

  it "exits unsuccessfully without REPLACE=1 when a different snapshot is active" do
    expect { run_task(file: fixture_path("valid.json")) }.to output(/outcome: imported/).to_stdout
    task.reenable
    status = nil
    expect { status = exit_status { run_task(file: fixture_path("valid_other.json")) } }.to output(/REPLACE=1/).to_stderr
    expect([ status, Review.count ]).to eq([ 1, 5 ])
  end

  it "replaces the active snapshot with REPLACE=1" do
    expect { run_task(file: fixture_path("valid.json")) }.to output(/outcome: imported/).to_stdout
    task.reenable
    expect { run_task(file: fixture_path("valid_other.json"), replace: "1") }.to output(/outcome: replaced\n.*rows: 2/m).to_stdout
  end

  it "exits unsuccessfully and lists invalid rows by position without printing review text" do
    status = nil
    expect { status = exit_status { run_task(file: fixture_path("invalid_rows.json")) } }
      .to output(/reviews\[1\]\.rating: must be an integer from 1 to 5\n.*reviews\[2\]: must be an object/m).to_stderr
    expect(status).to eq(1)
  end

  it "never prints review text when the file is malformed or has invalid rows" do
    %w[malformed.json invalid_rows.json].each do |name|
      expect { exit_status { run_task(file: fixture_path(name)) } }
        .to output(satisfy { |text| !text.include?("PRIVATE-REVIEW-BODY") }).to_stderr
      task.reenable
    end
  end

  it "lists the first 20 problems and counts the rest" do
    file = Tempfile.new([ "reviews", ".json" ])
    file.write(JSON.generate("reviews" => Array.new(25, "not an object")))
    file.close
    expect { exit_status { run_task(file: file.path) } }
      .to output(satisfy { |text| text.include?("reviews[19]: must be an object") && !text.include?("reviews[20]") && text.include?("... and 5 more") }).to_stderr
  ensure
    file&.unlink
  end

  it "exits unsuccessfully with usage help when FILE is missing" do
    status = nil
    expect { status = exit_status { run_task(file: nil) } }.to output(/Usage: FILE=reviews\.json/).to_stderr
    expect(status).to eq(1)
  end

  it "exits unsuccessfully when the file does not exist" do
    status = nil
    expect { status = exit_status { run_task(file: "does/not/exist.json") } }.to output(/File not found/).to_stderr
    expect(status).to eq(1)
  end
end
