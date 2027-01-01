local views_diagnostic = require("laravel.extensions.diagnostic.views"):new()

describe("views diagnostic", function()
  local log = {
    errors = {},
    error = function(self, message)
      table.insert(self.errors, message)
    end,
    debug = function() end,
  }

  before_each(function()
    log.errors = {}
  end)

  it("does nothing for an invalid buffer", function()
    local cut = views_diagnostic:new()
    cut.log = log
    cut.views_loader = {
      load = function()
        error("should not load views for an invalid buffer")
      end,
    }

    local ok = pcall(cut.handle, cut, 999999)

    assert.is_true(ok)
  end)

  it("does not raise when the php parser is unavailable", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local original = vim.treesitter.get_parser
    vim.treesitter.get_parser = function()
      error("no parser for 'php' language")
    end

    local cut = views_diagnostic:new()
    cut.log = log
    cut.views_loader = {
      load = function()
        return {}, nil
      end,
    }

    local ok = pcall(cut.handle, cut, bufnr)

    vim.treesitter.get_parser = original
    vim.api.nvim_buf_delete(bufnr, { force = true })

    assert.is_true(ok)
    assert.is_truthy(#log.errors > 0)
  end)

  if vim.env.LARAVEL_SKIP_PARSER_SPECS == "1" then
    print("skipping views diagnostic lookups: LARAVEL_SKIP_PARSER_SPECS=1")
    return
  end

  describe("view lookup", function()
    require("laravel.utils.treesitter_queries")

    --- Runs the diagnostic on a `view()` call per name and returns the flagged names.
    local function flagged(names, views)
      local lines = { "<?php" }
      for _, name in ipairs(names) do
        table.insert(lines, ("view('%s');"):format(name))
      end

      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)

      local cut = views_diagnostic:new()
      cut.log = log
      cut.views_loader = {
        load = function()
          return views, nil
        end,
      }

      local original, done = vim.diagnostic.set, false
      vim.diagnostic.set = function(...)
        original(...)
        done = true
      end
      local ok, err = pcall(cut.handle, cut, bufnr)
      local finished = vim.wait(1000, function()
        return done
      end, 5)
      vim.diagnostic.set = original

      local result = vim.tbl_map(function(diagnostic)
        return names[diagnostic.lnum]
      end, vim.diagnostic.get(bufnr))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.is_true(ok, err)
      assert.is_true(finished, "diagnostics were not published")
      return result
    end

    it("accepts a view that shares its name with a Livewire component", function()
      assert.same(
        {},
        flagged({ "mobile.index", "livewire.mobile.index" }, {
          { key = "mobile.index", path = "mobile/index.blade.php", isVendor = false, isLivewire = false },
          {
            key = "livewire.mobile.index",
            path = "livewire/mobile/index.blade.php",
            isVendor = false,
            isLivewire = true,
          },
        })
      )
    end)

    it("does not prefix the name of a Livewire view", function()
      assert.same(
        {},
        flagged({ "livewire.counter", "components.card", "pages::home" }, {
          { key = "livewire.counter", path = "livewire/counter.blade.php", isVendor = false, isLivewire = true },
          { key = "components.card", path = "components/card.blade.php", isVendor = false, isLivewire = true },
          { key = "pages::home", path = "pages/home.blade.php", isVendor = false, isLivewire = true },
        })
      )
    end)

    it("flags views that do not exist", function()
      assert.same(
        { "missing", "livewire.livewire.counter" },
        flagged({ "welcome", "missing", "livewire.livewire.counter" }, {
          { key = "welcome", path = "welcome.blade.php", isVendor = false, isLivewire = false },
          { key = "livewire.counter", path = "livewire/counter.blade.php", isVendor = false, isLivewire = true },
        })
      )
    end)
  end)
end)
