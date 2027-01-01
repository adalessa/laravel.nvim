local provider = require("laravel.providers.ui_select_provider")

describe("ui.select picker provider", function()
  local original_select = vim.ui.select

  after_each(function()
    vim.ui.select = original_select
  end)

  it("registers working renderers for the items passed by the picker manager", function()
    local bindings = {}
    provider.register({
      singletonIf = function(_, key, factory)
        bindings[key] = factory()
      end,
    })
    local pickers = bindings["pickers.ui.select"].pickers
    local entries = {
      artisan = { name = "route:list" },
      composer = { name = "install" },
      commands = { display = "Serve" },
      history = { name = "artisan", args = { "test" } },
      laravel = { signature = "Laravel routes" },
      make = { name = "make:model" },
      related = { class = "User", extra_information = "model" },
      resources = { name = "views" },
      routes = { uri = "/users" },
    }
    for name, item in pairs(entries) do
      local called = false
      vim.ui.select = function(items, opts, callback)
        called = true
        assert.equals(item, items[1])
        assert.is_string(opts.prompt, name .. " prompt")
        assert.is_string(opts.format_item(item))
        callback(nil)
      end
      require(pickers[name]).run({}, { item })
      assert.is_true(called, name)
    end
  end)

  it("runs the chosen Laravel command", function()
    local called = false
    local command = {
      signature = "Laravel routes",
      handle = function()
        called = true
      end,
    }
    vim.ui.select = function(items, _, callback)
      callback(items[1])
    end
    require("laravel.pickers.providers.ui_select.laravel").run({}, { command })
    assert.is_true(called)
  end)
end)
