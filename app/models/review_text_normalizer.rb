require "cgi/escape"

# Turns review title or content into the form used for keyword matching:
# decode HTML character references once, apply Unicode NFKC, case-fold,
# collapse runs of Unicode whitespace to one space and trim. A reference to an
# invalid code point (e.g. a lone surrogate) becomes U+FFFD instead of raising.
# Input is expected to be UTF-8, which JSON.parse guarantees.
# The original text is stored separately; this is only the matching form.
module ReviewTextNormalizer
  WHITESPACE_RUN = /[[:space:]]+/

  def self.call(text)
    CGI.unescapeHTML(text.to_s)
      .scrub("�")
      .unicode_normalize(:nfkc)
      .downcase(:fold)
      .gsub(WHITESPACE_RUN, " ")
      .strip
  end
end
