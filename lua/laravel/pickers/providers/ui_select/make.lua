local actions = require("laravel.pickers.common.actions")

local make_picker = {}

function make_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "Make commands",
      format_item = function(command)
        return command.name
      end,
      kind = "make",
    }, opts or {}),
    function(command)
      if command ~= nil then
        actions.make_run(command)
      end
    end
  )
end

return make_picker
