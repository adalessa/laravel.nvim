local laravel_picker = {}

function laravel_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "Laravel Commands",
      format_item = function(command)
        return command.signature
      end,
      kind = "laravel",
    }, opts or {}),
    function(command)
      if command ~= nil then
        command:handle()
      end
    end
  )
end

return laravel_picker
