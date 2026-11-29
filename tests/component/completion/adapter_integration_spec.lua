local nio = require("nio")
local a = nio.tests

local dispatcher = require("laravel.extensions.completion")
local app = require("laravel.core.app")
local cmp_source = require("laravel.extensions.completion.source")
local blink_source = require("laravel.extensions.completion.blink")

local function with_dispatcher(provider, fn)
  local previous_providers = dispatcher.providers
  local previous_is_active = app.isActive

  dispatcher.providers = { provider }
  app.isActive = function()
    return true
  end

  local ok, err = pcall(fn)

  dispatcher.providers = previous_providers
  app.isActive = previous_is_active

  if not ok then
    error(err, 0)
  end
end

local function with_notify(fn)
  local messages = {}
  local previous_notify = package.loaded["laravel.utils.notify"]

  package.loaded["laravel.utils.notify"] = {
    warn = function(message)
      table.insert(messages, message)
    end,
    error = function(message)
      table.insert(messages, message)
    end,
    info = function(message)
      table.insert(messages, message)
    end,
  }

  local ok, err = pcall(fn, messages)

  package.loaded["laravel.utils.notify"] = previous_notify

  if not ok then
    error(err, 0)
  end

  return messages
end

local function cmp_params()
  return {
    context = {
      bufnr = 1,
      filetype = "php",
      cursor = { row = 1, col = 14 },
      cursor_line = "return view('welcome')",
      cursor_before_line = "return view('we",
    },
  }
end

local function blink_context(bufnr)
  return {
    bufnr = bufnr,
    line = "return view('welcome')",
    cursor = { 0, 13 },
  }
end

local function new_blink_buf()
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[bufnr].filetype = "php"
  return bufnr
end

describe("completion adapters with the real dispatcher", function()
  a.it("returns provider items through the nvim-cmp adapter", function()
    with_dispatcher({
      name = "integration",
      matches = function()
        return true
      end,
      complete = function()
        return { { label = "from-provider" } }
      end,
    }, function()
      local source = cmp_source.new(dispatcher)
      local responses = {}
      source:complete(cmp_params(), function(response)
        table.insert(responses, response)
      end)
      nio.sleep(0)

      assert.same({ { label = "from-provider" } }, responses[1].items)
    end)
  end)

  a.it("returns provider items through the blink adapter", function()
    local bufnr = new_blink_buf()
    with_dispatcher({
      name = "integration",
      matches = function()
        return true
      end,
      complete = function()
        return { { label = "from-provider" } }
      end,
    }, function()
      local source = blink_source.new({ completion = dispatcher })
      local responses = {}
      source:get_completions(blink_context(bufnr), function(response)
        table.insert(responses, response)
      end)
      nio.sleep(0)

      assert.same({ { label = "from-provider" } }, responses[1].items)
    end)
    vim.api.nvim_buf_delete(bufnr, { force = true })
  end)

  a.it("surfaces a provider error through the nvim-cmp adapter", function()
    with_dispatcher({
      name = "integration",
      matches = function()
        return true
      end,
      complete = function()
        return nil, "loader failed"
      end,
    }, function()
      local source = cmp_source.new(dispatcher)
      local responses = {}
      local messages = with_notify(function()
        source:complete(cmp_params(), function(response)
          table.insert(responses, response)
        end)
        nio.sleep(0)
      end)

      assert.same({}, responses[1].items)
      assert.is_truthy(table.concat(messages, "\n"):find("loader failed", 1, true))
    end)
  end)

  a.it("surfaces a provider error through the blink adapter", function()
    local bufnr = new_blink_buf()
    with_dispatcher({
      name = "integration",
      matches = function()
        return true
      end,
      complete = function()
        return nil, "loader failed"
      end,
    }, function()
      local source = blink_source.new({ completion = dispatcher })
      local responses = {}
      local messages = with_notify(function()
        source:get_completions(blink_context(bufnr), function(response)
          table.insert(responses, response)
        end)
        nio.sleep(0)
      end)

      assert.same({}, responses[1].items)
      assert.is_truthy(table.concat(messages, "\n"):find("loader failed", 1, true))
    end)
    vim.api.nvim_buf_delete(bufnr, { force = true })
  end)
end)
