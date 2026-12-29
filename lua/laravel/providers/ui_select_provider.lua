---@type laravel.providers.provider
local ui_select_provider = { name = "laravel.providers.ui_select_provider" }

function ui_select_provider.register(app)
  app:singletonIf("pickers.ui.select", function()
    return {
      check = function()
        return true
      end,
      pickers = {
        laravel = "laravel.pickers.providers.ui_select.laravel",
        artisan = "laravel.pickers.providers.ui_select.artisan",
        composer = "laravel.pickers.providers.ui_select.composer",
        routes = "laravel.pickers.providers.ui_select.routes",
        make = "laravel.pickers.providers.ui_select.make",
        related = "laravel.pickers.providers.ui_select.related",
        resources = "laravel.pickers.providers.ui_select.resources",
        commands = "laravel.pickers.providers.ui_select.commands",
        history = "laravel.pickers.providers.ui_select.history",
      },
    }
  end)
end

return ui_select_provider
