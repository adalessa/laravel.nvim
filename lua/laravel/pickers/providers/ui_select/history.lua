local history_picker = {}

function history_picker.run(opts, items)
  vim.ui.select(
    items,
    vim.tbl_extend("force", {
      prompt = "History",
      format_item = function(command)
        return string.format("%s %s", command.name, table.concat(command.args, " "))
      end,
      kind = "history",
    }, opts or {}),
    function(command)
      if command ~= nil then
        Laravel.run(command.name, command.args, command.opts)
      end
    end
  )
end

return history_picker
