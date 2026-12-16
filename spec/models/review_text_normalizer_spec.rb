require "rails_helper"

RSpec.describe ReviewTextNormalizer do
  def normalize(text) = described_class.call(text)

  it "decodes the HTML character references found in the source data" do
    expect(normalize("it&#39;s &#34;ok&#34; &amp; &lt;b&gt;")).to eq("it's \"ok\" & <b>")
  end

  it "decodes character references only once" do
    expect(normalize("&amp;lt;b&amp;gt; &amp;#39;")).to eq("&lt;b&gt; &#39;")
  end

  it "decodes before normalizing so decoded letters are case-folded too" do
    expect(normalize("&#70;UN &#x47;ame")).to eq("fun game")
  end

  it "applies Unicode NFKC normalization" do
    expect(normalize("ｆｕｎ ﬁx ①")).to eq("fun fix 1")
  end

  it "case-folds rather than only downcasing" do
    expect(normalize("Fun GAME Straße")).to eq("fun game strasse")
  end

  it "collapses runs of Unicode whitespace into one space and trims the ends" do
    expect(normalize(" \tfun\n\n game   now \r\n")).to eq("fun game now")
  end

  it "returns valid UTF-8 with replacement characters for a reference to an invalid code point" do
    result = normalize("a&#xD800;b")
    expect(result).to be_valid_encoding
    expect(result).to match(/\Aa\uFFFD+b\z/)
  end

  it "normalizes a non-string value through its string form without raising" do
    expect(normalize(42)).to eq("42")
  end

  it "reads binary-encoded input as UTF-8" do
    expect(normalize("Caf\xC3\xA9 &amp; BAR".b)).to eq("café & bar")
  end

  it "returns an empty string for nil or blank text" do
    expect([ normalize(nil), normalize(""), normalize(" \n ") ]).to all(eq(""))
  end
end
