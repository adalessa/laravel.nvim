local resources_picker = require("laravel.pickers.providers.ui_select.resources")

describe("ui.select resources picker", function()
  local original_select = vim.ui.select
  local directory

  before_each(function()
    directory = vim.fn.tempname()
    vim.fn.mkdir(directory, "p")
  end)

  after_each(function()
    vim.ui.select = original_select
    vim.cmd("silent! %bwipeout!")
    vim.fn.delete(directory, "rf")
  end)

  -- Selects the resource first and then the given file, or cancels when nil.
  local function pick(file)
    local calls = 0
    vim.ui.select = function(items, _, on_choice)
      calls = calls + 1
      if calls == 1 then
        on_choice(items[1])
        return
      end
      if file then
        assert.is_true(vim.tbl_contains(items, file))
      end
      on_choice(file)
    end

    resources_picker.run({}, { { name = "Models", path = directory } })
    assert.equals(2, calls)
  end

  for _, file in ipairs({ "User.php", "My Model.php", "[id] #1 %.php" }) do
    it("opens the selected file: " .. file, function()
      vim.fn.writefile({ "<?php" }, directory .. "/" .. file)

      pick(file)

      assert.equals(vim.uv.fs_realpath(directory .. "/" .. file), vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0)))
    end)
  end

  it("does nothing when the file selection is cancelled", function()
    vim.fn.writefile({ "<?php" }, directory .. "/User.php")
    local buffer = vim.api.nvim_get_current_buf()

    pick(nil)

    assert.equals(buffer, vim.api.nvim_get_current_buf())
  end)
end)
