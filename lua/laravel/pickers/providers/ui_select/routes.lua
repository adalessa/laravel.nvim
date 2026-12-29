local actions = require("laravel.pickers.common.actions")

local routes_picker = {}

function routes_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "Laravel Routes",
      format_item = function(route)
        return route.name or route.uri
      end,
      kind = "routes",
    }, opts or {}),
    function(route)
      if route ~= nil then
        actions.open_route(route)
      end
    end
  )
end

return routes_picker
