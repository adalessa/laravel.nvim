local Error = require("laravel.utils.error")

local function fake_app(get_executable)
  local app = setmetatable({}, {
    __call = function(_, name)
      if name == "env" then
        return {
          environment = { name = "testing", condition = {}, commands = {} },
          getExecutable = get_executable,
        }
      end

      if name == "laravel.core.options_manager" then
        return {
          get = function()
            return false
          end,
        }
      end

      if name == "laravel.providers.extensions_provider" then
        return { extensions = {} }
      end

      error("unexpected service: " .. tostring(name))
    end,
  })

  app.isActive = function()
    return true
  end

  return app
end

local function run_check(app)
  local messages = {}
  local previous_laravel = package.loaded["laravel"]
  local previous_health = package.loaded["laravel.health"]
  local previous_vim_health = vim.health

  package.loaded["laravel"] = { app = app }
  package.loaded["laravel.health"] = nil
  vim.health = {
    start = function(message)
      table.insert(messages, "start:" .. message)
    end,
    ok = function(message)
      table.insert(messages, "ok:" .. message)
    end,
    info = function(message)
      table.insert(messages, "info:" .. message)
    end,
    warn = function(message)
      table.insert(messages, "warn:" .. message)
    end,
    error = function(message)
      table.insert(messages, "error:" .. message)
    end,
  }

  local ok, result = pcall(function()
    require("laravel.health").check()
    return table.concat(messages, "\n")
  end)

  package.loaded["laravel"] = previous_laravel
  package.loaded["laravel.health"] = previous_health
  vim.health = previous_vim_health

  if not ok then
    error(result, 0)
  end

  return result
end

describe("health report", function()
  it("reports a missing composer executable", function()
    local output = run_check(fake_app(function()
      return {}, Error:new("Executable 'composer' not found")
    end))

    assert.is_truthy(output:find("Composer executable not found", 1, true))
  end)

  it("reports a composer executable when it is available", function()
    local output = run_check(fake_app(function()
      return { "composer" }
    end))

    assert.is_truthy(output:find("Composer executable found", 1, true))
  end)
end)
