local preview_dialog
local custom_by_sprite = {}

function init(plugin)
    if not app.isUIAvailable then
        return
    end

    local function import_module(relative_path)
        return dofile(app.fs.joinPath(plugin.path, relative_path))
    end

    local uv = import_module("core/uv.lua")
    local renderer = import_module("core/renderer.lua")
    local preview = import_module("ui/preview.lua")
    local catalog = import_module("ui/languages.lua")
    local exporter = import_module("core/export.lua")
    local importer = import_module("core/import.lua")

    plugin:newCommand{
        id = "SixFaceCubePreview",
        title = "Cube Preview",
        group = "view_canvas_helpers",
        onclick = function()
            if preview_dialog then
                preview_dialog:close()
            end

            preview_dialog = preview.open_dialog(uv, renderer, plugin.preferences, custom_by_sprite, function()
                preview_dialog = nil
            end, plugin.version, catalog, exporter, importer)
        end
    }
end

function exit(plugin)
    if preview_dialog then
        preview_dialog:close()
    end
end
