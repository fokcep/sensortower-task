require "rails_helper"

RSpec.describe WilsonInterval do
  def bounds(successes, trials)
    interval = described_class.new(successes: successes, trials: trials)
    [ interval.lower_percent, interval.upper_percent ]
  end

  # Reference values computed independently (Python, same formula and z) and
  # rounded to four decimals.
  it "matches independently computed 95% Wilson bounds" do
    expect({ [ 5, 232 ] => bounds(5, 232), [ 18, 232 ] => bounds(18, 232), [ 3, 21 ] => bounds(3, 21), [ 1, 2 ] => bounds(1, 2) })
      .to eq({ [ 5, 232 ] => [ 0.924, 4.945 ], [ 18, 232 ] => [ 4.9638, 11.9295 ], [ 3, 21 ] => [ 4.981, 34.6361 ], [ 1, 2 ] => [ 9.4531, 90.5469 ] })
  end

  it "gives 0.924 to 4.945 percent for 5 matches among 232 reviews" do
    expect(bounds(5, 232)).to eq([ 0.924, 4.945 ])
  end

  it "starts at exactly 0 when nothing matches" do
    expect([ bounds(0, 10), bounds(0, 1) ]).to eq([ [ 0.0, 27.7533 ], [ 0.0, 79.3451 ] ])
  end

  it "ends at exactly 100 when everything matches, despite floating-point error" do
    expect([ bounds(10, 10), bounds(1, 1) ]).to eq([ [ 72.2467, 100.0 ], [ 20.6549, 100.0 ] ])
  end

  # Unrounded, the formula gives -1.4e-17 for 0 of 21 and 1.0000000000000002
  # for 16 of 16. This pins the reported values (rounding alone already gives
  # them, so it does not distinguish the clamp, which is a guard).
  it "reports exactly 0 and 100 where the unrounded formula leaves the range" do
    expect([ bounds(0, 21).first, bounds(16, 16).last ]).to eq([ 0.0, 100.0 ])
    expect(bounds(0, 21).first.to_s).to eq("0.0")
  end

  it "stays within 0 to 100 and contains the observed share for every small sample" do
    (1..30).each do |trials|
      (0..trials).each do |successes|
        lower, upper = bounds(successes, trials)
        share = successes * 100.0 / trials
        expect(lower).to be_between(0, share), "#{successes}/#{trials}: lower #{lower}"
        expect(upper).to be_between(share, 100), "#{successes}/#{trials}: upper #{upper}"
      end
    end
  end

  it "is symmetric: the bounds for x of n mirror those for n - x of n" do
    lower, upper = bounds(7, 40)
    mirrored_lower, mirrored_upper = bounds(33, 40)
    expect([ (100 - upper).round(4), (100 - lower).round(4) ]).to eq([ mirrored_lower, mirrored_upper ])
  end

  it "describes itself as a 95% Wilson interval" do
    expect(described_class.new(successes: 5, trials: 232).to_h)
      .to eq(method: "wilson", level: 0.95, lower_percent: 0.924, upper_percent: 4.945)
  end

  it "rejects an empty sample or more successes than trials" do
    expect { described_class.new(successes: 0, trials: 0) }.to raise_error(ArgumentError)
    expect { described_class.new(successes: 3, trials: 2) }.to raise_error(ArgumentError)
    expect { described_class.new(successes: -1, trials: 2) }.to raise_error(ArgumentError)
  end
end
