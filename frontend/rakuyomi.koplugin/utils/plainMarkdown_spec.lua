local plainMarkdown = require("utils/plainMarkdown")

describe("plainMarkdown", function()
  it("drops emphasis marks", function()
    assert.are.equal("bold and italic and both", plainMarkdown("**bold** and *italic* and ***both***"))
    assert.are.equal("under and score", plainMarkdown("__under__ and _score_"))
    assert.are.equal("see file_name_here", plainMarkdown("see file_name_here"))
  end)

  it("keeps escaped characters", function()
    assert.are.equal("5*3 and *not italic*", plainMarkdown("5\\*3 and \\*not italic\\*"))
  end)

  it("keeps link text and drops images", function()
    assert.are.equal("Read on MangaDex now", plainMarkdown("Read on [MangaDex](https://mangadex.org) now![cover](x.png)"))
  end)

  it("drops headings, quotes and rules, with list bullets", function()
    local input = "### Synopsis\n> A story.\n---\n- one\n* two\n___"
    assert.are.equal("Synopsis\nA story.\n* one\n* two", plainMarkdown(input))
    assert.are.equal("Title", plainMarkdown("## Title ##"))
    assert.are.equal("C#", plainMarkdown("# C#"))
  end)

  it("keeps unmatched stars", function()
    assert.are.equal("5 * 3 = 15", plainMarkdown("5 * 3 = 15"))
  end)

  it("handles mixed HTML and entities", function()
    assert.are.equal("Line one\nLine two & more", plainMarkdown("Line one<br>Line <b>two</b> &amp; more"))
    assert.are.equal(
      "It\226\128\153s \226\128\148 ok\226\128\166",
      plainMarkdown("It&#8217;s &mdash; ok&hellip;")
    )
    assert.are.equal("It\226\128\153s", plainMarkdown("It&#x2019;s"))
  end)

  it("keeps autolinks and comparisons", function()
    assert.are.equal(
      "see https://example.com and 2 < 3 > 1",
      plainMarkdown("see <https://example.com> and 2 < 3 > 1")
    )
    assert.are.equal("mail a@b.com", plainMarkdown("mail <a@b.com>"))
  end)

  it("tidies blank lines and nil for nothing", function()
    assert.are.equal("a\n\nb", plainMarkdown("a\n\n\n\n\nb"))
    assert.is_nil(plainMarkdown(""))
    assert.is_nil(plainMarkdown(nil))
    assert.is_nil(plainMarkdown("***\n---"))
  end)
end)
