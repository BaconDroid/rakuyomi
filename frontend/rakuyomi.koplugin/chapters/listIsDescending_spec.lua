local listIsDescending = require('chapters/listIsDescending')
describe('listIsDescending', function()
  local function nums(...)
    local out = {}
    for _, n in ipairs({ ... }) do table.insert(out, { chapter_num = n }) end
    return out
  end
  it('reads an ascending list', function() assert.is_false(listIsDescending(nums(1, 2, 3))) end)
  it('reads a descending list', function() assert.is_true(listIsDescending(nums(3, 2, 1))) end)
  it('sees past one unnumbered entry', function()
    local chapters = nums(1, 2)
    table.insert(chapters, 2, { chapter_num = nil })
    assert.is_false(listIsDescending(chapters))
  end)
  it('gives up when nothing is numbered', function()
    assert.is_nil(listIsDescending({ { chapter_num = nil }, { chapter_num = nil } }))
  end)

  local function vol(volume_num, chapter_num)
    return { volume_num = volume_num, chapter_num = chapter_num }
  end

  it('reads an ascending list whose chapter numbers restart each volume', function()
    assert.is_false(listIsDescending({
      vol(1, 1), vol(1, 2), vol(2, 1), vol(2, 2),
    }))
  end)

  it('reads the same list reversed as descending', function()
    assert.is_true(listIsDescending({
      vol(2, 2), vol(2, 1), vol(1, 2), vol(1, 1),
    }))
  end)

  it('reads volume before chapter across a volume boundary', function()
    assert.is_false(listIsDescending({ vol(1, 5), vol(2, 1) }))
    assert.is_true(listIsDescending({ vol(2, 1), vol(1, 5) }))
  end)

  it('ignores volumes in a mixed list that keeps its source order', function()
    local chapters = {
      vol(1, 1),
      vol(nil, 1),
      { volume_num = nil, chapter_num = nil, title = 'Bonus' },
      vol(1, 2),
      vol(nil, 2),
    }
    assert.is_false(listIsDescending(chapters))
  end)
end)
