local actions = require("laravel.pickers.common.actions")

local related_picker = {}

function related_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "Related Files",
      format_item = function(relation)
        return relation.class .. " " .. relation.extra_information
      end,
      kind = "related",
    }, opts or {}),
    function(relation)
      if relation ~= nil then
        actions.open_relation(relation)
      end
    end
  )
end

return related_picker
