local app = require("laravel").app

local M = {}

local report_start = vim.health.start
local report_ok = vim.health.ok
local report_info = vim.health.info
local report_warn = vim.health.warn
local report_error = vim.health.error

M.check = function()
  report_start("External Dependencies")
  if vim.fn.executable("rg") == 1 then
    report_ok("rg installed")
  else
    report_error("ripgrep is missing, is required for finding view usage", { "Installed from your package manager" })
  end

  if vim.fn.executable("jq") == 1 then
    report_ok("jq installed")
  else
    report_warn(
      "jq is missing, although it is not required, is a nice tool to have",
      { "Install it from your package manager or from `https://jqlang.org/download/`" }
    )
  end

  report_start("Plugin Dependencies")

  local ok_nui, _ = pcall(require, "nui.popup")
  if ok_nui then
    report_ok("Nui is installed")
  else
    report_error(
      "Nui is not installed, this is use to create the UI for the command",
      { "Install it from `https://github.com/MunifTanjim/nui.nvim`" }
    )
  end

  local ok_nio, _ = pcall(require, "nio")
  if ok_nio then
    report_ok("Nio is Installed")
  else
    report_error(
      "NIO is not installed, this is use to handle async functionalities",
      { "Install it from `https://github.com/nvim-neotest/nvim-nio`" }
    )
  end

  local ok_cmp = pcall(require, "cmp")
  local ok_blink = pcall(require, "blink.cmp")

  if ok_cmp then
    report_ok("nvim-cmp is installed")
  end

  if ok_blink then
    report_ok("blink.cmp is installed")
  end

  if not ok_cmp and not ok_blink then
    report_warn("No completion engine installed, completion source is available for nvim-cmp and blink.cmp", {
      "Install one of `https://github.com/hrsh7th/nvim-cmp` or `https://github.com/Saghen/blink.cmp`",
    })
  end

  report_start("Pickers")
  local enable = app("laravel.core.options_manager").get("features.pickers.enable")
  report_info("Enabled: " .. (enable and "Yes" or "No"))
  if enable then
    local picker = app("laravel.core.options_manager").get("features.pickers.provider")
    report_info("Selected Picker: " .. picker)
    local provider = app("pickers." .. picker)
    if provider.check() then
      report_ok("Picker check successfull")
    else
      report_error(
        "Picker check failed",
        { "Check your configuration change picker or install the required dependencies" }
      )
    end
  end

  report_start("Environment")

  if not app:isActive() then
    report_error(
      "Environment not configure for this directory, no more checks",
      { "Check project is laravel, current directory `:pwd` is the root of laravel project" }
    )
    return
  end

  report_ok("Environment setup successful")

  report_info("Name: " .. app("env").environment.name)
  report_info("Condition: ")
  report_info(vim.inspect(app("env").environment.condition))
  report_info("Commands: ")
  report_info(vim.inspect(app("env").environment.commands))

  report_start("Composer")

  local composer, composer_err = app("env"):getExecutable("composer")
  if composer_err or not composer then
    local detail = composer_err and composer_err:toString() or "composer is not installed"
    report_error("Composer executable not found can't check dependencies: " .. detail)
  else
    report_ok("Composer executable found")
  end

  report_start("Extensions")
  vim.iter(app("laravel.providers.extensions_provider").extensions or {}):each(function(ext)
    report_info("Name: " .. ext.name)
    report_info("Module: " .. ext.module)
    report_info("Registered: " .. (ext.registered and "Yes" or "No"))
    report_info("Booted: " .. (ext.booted and "Yes" or "No"))
  end)
end

return M
