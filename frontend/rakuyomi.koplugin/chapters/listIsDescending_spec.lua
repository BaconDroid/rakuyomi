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

  it('reads volume before chapter when a chapter is missing', function()
    local chapters = {
      vol(1, 2),
      { volume_num = 1, chapter_num = nil },
      vol(2, 1),
      vol(2, 2),
    }
    assert.is_false(listIsDescending(chapters))
  end)
end)
