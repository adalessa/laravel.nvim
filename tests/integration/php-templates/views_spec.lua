local template = require("laravel.php-templates.views")

local function write(path, content)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(vim.split(content, "\n"), path)
end

---@param files string[] paths relative to the project root
---@param livewire integer Livewire major version
---@return table<string, laravel.dto.artisan_views[]> entries grouped by key
local function run_template(files, livewire)
  local root = vim.fn.tempname()
  write(root .. "/vendor/composer/autoload_psr4.php", "<?php return [];")
  for _, file in ipairs(files) do
    write(root .. "/" .. file, "<div></div>")
  end

  local runtime = table.concat(vim.fn.readfile("tests/fixtures/php-templates/views_runtime.php"), "\n")
  local before, after = unpack(vim.split(runtime, "// __TEMPLATE__", { plain = true }))
  local script = root .. "/run.php"
  write(script, before .. template .. after)

  local result = vim.system({ "php", script, root, tostring(livewire) }, { text = true }):wait()
  vim.fn.delete(root, "rf")
  assert.equals(0, result.code, (result.stdout or "") .. (result.stderr or ""))

  local grouped = {}
  for _, view in ipairs(vim.json.decode(result.stdout)) do
    grouped[view.key] = grouped[view.key] or {}
    table.insert(grouped[view.key], view)
  end
  return grouped
end

describe("views template", function()
  it("is valid php", function()
    local file = vim.fn.tempname() .. ".php"
    write(file, "<?php\n" .. template)

    local result = vim.system({ "php", "-l", file }, { text = true }):wait()
    vim.fn.delete(file)

    assert.equals(0, result.code, (result.stdout or "") .. (result.stderr or ""))
  end)

  it("keeps a view and a Livewire 4 component that share a component name", function()
    local views = run_template({
      "resources/views/mobile/index.blade.php",
      "resources/views/livewire/mobile/index.blade.php",
    }, 4)

    assert.is_not_nil(views["mobile.index"])
    assert.equals("resources/views/mobile/index.blade.php", views["mobile.index"][1].path)
    assert.is_false(views["mobile.index"][1].isLivewire)
    assert.is_not_nil(views["livewire.mobile.index"])
    assert.equals("resources/views/livewire/mobile/index.blade.php", views["livewire.mobile.index"][1].path)
    assert.is_true(views["livewire.mobile.index"][1].isLivewire)
  end)

  it("returns each view name only once", function()
    local views = run_template({
      "resources/views/mobile/index.blade.php",
      "resources/views/livewire/mobile/index.blade.php",
      "resources/views/components/card.blade.php",
      "resources/views/welcome.blade.php",
    }, 4)

    for key, entries in pairs(views) do
      assert.equals(1, #entries, key .. " is duplicated")
    end
  end)

  it("keeps the view name of components outside the livewire directory", function()
    local views = run_template({
      "resources/views/components/card.blade.php",
      "resources/views/pages/home.blade.php",
    }, 4)

    assert.is_true(views["components.card"][1].isLivewire)
    assert.is_true(views["pages.home"][1].isLivewire)
    assert.is_true(views["pages::home"][1].isLivewire)
  end)

  it("keeps the full view name for Livewire 3", function()
    local views = run_template({
      "resources/views/livewire/counter.blade.php",
      "vendor/acme/mail/button.blade.php",
    }, 3)

    assert.is_true(views["livewire.counter"][1].isLivewire)
    assert.is_nil(views["counter"])
    assert.is_true(views["mail::button"][1].isVendor)
  end)
end)
