local actions = require("laravel.pickers.common.actions")

local resources_picker = {}

function resources_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "Resources",
      format_item = function(resource)
        return resource.name
      end,
      kind = "resources",
    }, opts or {}),
    function(resource)
      if resource ~= nil then
        actions.open_resource(resource)
      end
    end
  )
end

return resources_picker
