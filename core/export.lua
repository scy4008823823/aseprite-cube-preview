local exporter = {}

-- Same order as uv.faces. Front is north, right is east.
exporter.suffixes = {
    minecraft_style = { "north", "east", "south", "west", "up", "down" },
    relative = { "front", "right", "back", "left", "up", "down" }
}

local function build_default_path(sprite, preferences)
    local folder = preferences.export_folder
    local title = app.fs.fileTitle(sprite.filename)

    if not folder or not app.fs.isDirectory(folder) then
        folder = app.fs.filePath(sprite.filename)
    end

    if folder == "" then
        folder = app.fs.userDocsPath
    end

    if title == "" then
        title = "block"
    end

    return app.fs.joinPath(folder, title .. ".png")
end

local function build_plan(filename, scheme, source_path, locale)
    local folder = app.fs.filePath(filename)
    local title = app.fs.fileName(filename):gsub("%.[Pp][Nn][Gg]$", "")

    if not app.fs.isDirectory(folder) or title:match("^%s*$") or title:find('[<>:"/\\|?*%c]')
        or title:find("[. ]$") then
        return nil, locale.bad_path
    end

    local plan = { folder = folder, conflicts = {} }
    local token = ".cube-" .. math.random(10000000, 99999999)
    for face_index, suffix in ipairs(exporter.suffixes[scheme]) do
        local name = title .. "_" .. suffix .. ".png"
        local path = app.fs.joinPath(folder, name)

        if source_path ~= "" and app.fs.normalizePath(path):lower() == app.fs.normalizePath(source_path):lower() then
            return nil, locale.source
        end

        local entry = {
            path = path, staged = path .. token .. ".png", backup = path .. token .. ".bak",
            existed = app.fs.isFile(path)
        }

        if app.fs.isDirectory(path) or app.fs.isFile(entry.staged) or app.fs.isFile(entry.backup) then
            return nil, locale.bad_path
        end

        if entry.existed then
            table.insert(plan.conflicts, name)
        end

        plan[face_index] = entry
    end

    return plan
end

local function commit_slices(plan, texture, faces, reverse_ew)
    for index, entry in ipairs(plan) do
        local slice = Image(texture, faces[index])
        if reverse_ew and (index == 2 or index == 4) then
            slice:flip(FlipType.HORIZONTAL)
        end
        assert(slice:saveAs(entry.staged), entry.path)
    end

    for _, entry in ipairs(plan) do
        if entry.existed then
            assert(os.rename(entry.path, entry.backup))
            entry.backed_up = true
        end

        assert(not app.fs.isFile(entry.path), entry.path)
        assert(os.rename(entry.staged, entry.path))
        entry.installed = true
    end
end

local function clean_entry(entry, committed)
    if not committed and entry.installed then
        assert(os.remove(entry.path))
    end

    if entry.backed_up then
        if committed then
            assert(os.remove(entry.backup))
        else
            assert(os.rename(entry.backup, entry.path))
        end
    end

    if app.fs.isFile(entry.staged) then
        assert(os.remove(entry.staged))
    end
end

function exporter.export_slices(texture, faces, filename, scheme, source_path, locale, reverse_ew)
    local plan, message = build_plan(filename, scheme, source_path, locale)

    if not plan then
        return false, message
    end

    if #plan.conflicts > 0 then
        local lines = { locale.confirm, plan.folder, table.unpack(plan.conflicts) }
        local choice = app.alert{ title = locale.export, text = lines, buttons = { locale.cancel, locale.replace } }

        if choice ~= 2 then
            return false
        end
    end

    local flip_sides = scheme == "minecraft_style" and reverse_ew ~= false
    local committed, failure = pcall(commit_slices, plan, texture, faces, flip_sides)
    local cleaned = true
    for _, entry in ipairs(plan) do
        local restored = pcall(clean_entry, entry, committed)
        cleaned = cleaned and restored
    end

    if not cleaned then
        return committed, locale.recovery
    end

    if not committed then
        return false, locale.failed .. " — " .. tostring(failure)
    end

    return true, locale.exported .. " " .. plan.folder
end

function exporter.show_dialog(uv, layout, custom_faces, locale, preferences)
    local sprite = app.sprite
    local faces, columns, rows = uv.build_faces(layout, sprite.width, sprite.height, custom_faces)

    if not faces then
        app.alert(locale.invalid:format(columns, rows))
        return
    end

    for index = 1, 6 do
        if not faces[index] then
            app.alert(locale.missing)
            return
        end
    end

    local texture = Image(sprite.width, sprite.height, ColorMode.RGB)
    texture:drawSprite(sprite, app.frame.frameNumber)
    local dialog = Dialog{ title = locale.export }
    local scheme = preferences.export_scheme == "relative" and "relative" or "minecraft_style"
    local pairs_by_axis = { { 1, 3 }, { 4, 2 }, { 5, 6 } }

    local function build_suffix_pair(pair)
        local names = exporter.suffixes[scheme]
        return "_" .. names[pair[1]] .. "  /  _" .. names[pair[2]]
    end

    local function on_scheme_change()
        scheme = dialog.data.scheme == locale.relative and "relative" or "minecraft_style"
        dialog:modify{ id = "reverse_ew", enabled = scheme == "minecraft_style" }
        for axis, pair in ipairs(pairs_by_axis) do
            dialog:modify{ id = "suffix_" .. axis, text = build_suffix_pair(pair) }
        end
    end

    dialog:file{ id = "path", label = locale.destination, title = locale.destination,
        save = true, entry = true, filename = build_default_path(sprite, preferences), filetypes = { "png" } }
    dialog:combobox{ id = "scheme", label = locale.scheme, options = { "minecraft_style", locale.relative },
        option = scheme == "relative" and locale.relative or "minecraft_style", onchange = on_scheme_change }
    dialog:check{ id = "reverse_ew", text = locale.reverse_ew, selected = preferences.export_reverse_ew ~= false,
        enabled = scheme == "minecraft_style" }
    for axis, pair in ipairs(pairs_by_axis) do
        dialog:label{ id = "suffix_" .. axis, text = build_suffix_pair(pair),
            label = locale.faces[pair[1]] .. " / " .. locale.faces[pair[2]] }
    end

    dialog:button{ text = locale.export, onclick = function()
        local settings = dialog.data
        local saved, message = exporter.export_slices(texture, faces, settings.path, scheme, sprite.filename, locale,
            settings.reverse_ew)

        if saved then
            preferences.export_folder = app.fs.filePath(settings.path)
            preferences.export_scheme = scheme
            preferences.export_reverse_ew = settings.reverse_ew
            dialog:close()
        end

        if message then
            app.alert{ title = locale.export, text = message }
        end
    end }
    dialog:button{ text = locale.cancel }
    dialog:show()
end

return exporter
