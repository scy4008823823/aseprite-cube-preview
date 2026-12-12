-- Batch mode has no windows. Substitute only the widgets and timer,
-- leaving the real editor documents, compositing and event listeners active.
local controls = {}
local captions = {}
local tick_timer
local dialog = { data = {} }
local function register_control(_, options)
    if options.onpaint and options.onmousedown and not options.id then
        table.insert(captions, options)
    end
    if options.id then
        controls[options.id] = options
        dialog.data[options.id] = options.option or options.selected or options.color
    end
end

for _, widget_type in ipairs({ "canvas", "combobox", "check", "button", "color", "label" }) do
    dialog[widget_type] = register_control
end

function dialog:newrow() end
function dialog:samerow() end
function dialog:show() end
function dialog:repaint() end
function dialog:modify(options)
    if options.selected ~= nil then
        dialog.data[options.id] = options.selected
    end

    if options.option then
        dialog.data[options.id] = options.option
    end

    if options.text then
        controls[options.id].text = options.text
    end
end

local function build_dialog(options)
    assert(options.title == "Cube Preview v1.2.1")
    dialog.close = options.onclose
    return dialog
end

local function build_timer(options)
    tick_timer = options.ontick
    return { start = function() end, stop = function() end }
end

local environment = setmetatable({ Dialog = build_dialog, Timer = build_timer }, { __index = _G })
local preview = assert(loadfile("ui/preview.lua", "t", environment))()
local uv = dofile("core/uv.lua")
local renderer = dofile("core/renderer.lua")
local current_view
for _, mapping_name in ipairs({ "build_mapping", "build_smooth_mapping" }) do
    local build_mapping = renderer[mapping_name]
    renderer[mapping_name] = function(view, ...)
        current_view = view

        return build_mapping(view, ...)
    end
end

local render_image = renderer.render_image
local renders, last_color, smooth_preview, render_size = 0, nil, false, 0
renderer.render_image = function(mapping, texture, output)
    render_image(mapping, texture, output)
    last_color = texture:getPixel(17, 17)
    smooth_preview = mapping.grid ~= nil
    render_size = output.width
    renders = renders + 1
end

local sprite = Sprite(64, 48)
local bindings = {}
local preferences = { layout = "十字展开" }
local catalog = dofile("ui/languages.lua")
local importer = { show_dialog = function() return Sprite(64, 48) end }
preview.open_dialog(uv, renderer, preferences, bindings, function() end, "1.2.1", catalog, {}, importer)
assert(dialog.data.language == "English")
assert(dialog.data.layout == "Cross")
tick_timer()
tick_timer()
assert(renders == 1 and last_color == 0)
assert(smooth_preview)
assert(dialog.data.reverse_ew and current_view.reverse_ew)
captions[3].onmousedown{ button = MouseButton.LEFT }
tick_timer()
assert(renders == 2 and not current_view.reverse_ew)
assert(preferences.preview_reverse_ew == false and preferences.export_reverse_ew == nil)
dialog.data.reverse_ew = true
controls.reverse_ew.onclick()
tick_timer()
assert(current_view.reverse_ew)
controls.cube.onwheel{ deltaY = 1 }
tick_timer()
assert(not smooth_preview)
for tick = 1, 4 do
    tick_timer()
end

assert(smooth_preview, "restore smooth preview after zoom")
app.useTool{ tool = "pencil", color = Color{r=255, g=30, b=20}, points = { Point(17,17), Point(20,22) } }
tick_timer()
assert(last_color == app.pixelColor.rgba(255,30,20,255), "brush")
app.undo()
tick_timer()
assert(last_color == 0, "undo")
app.redo()
tick_timer()
assert(last_color ~= 0, "redo")
dialog.data.layout = "Custom"
controls.layout.onchange()
sprite.selection = Selection(Rectangle(12,12,16,16))
controls.bind.onclick()
tick_timer()
assert(bindings[sprite.id]["Front"].x == 12)
dialog.data.language = "简体中文"
controls.language.onchange()
tick_timer()
assert(preferences.language == "zh-CN" and dialog.data.layout == "自定义")
local context = { height = 14, measureText = function() return { height = 10 } end }
function context:fillText(text, x) assert(text == "反向东西面" and x == 0) end
captions[3].onpaint{ context = context }
assert(controls.import.text == "切片导入")
assert(dialog.data.face == "前" and dialog.data.style == "平滑")
controls.unbind.onclick()
assert(not bindings[sprite.id]["Front"])
dialog.data.language = "English"
controls.language.onchange()
assert(dialog.data.face == "Front" and dialog.data.layout == "Custom")
local function select_style(style)
    local settings = dialog.data
    settings.style = style
    controls.style.onchange()
    settings.shading = dialog.data.shading
    settings.wireframe = dialog.data.wireframe
    dialog.data = settings
    tick_timer()
end

for _, button in ipairs({ MouseButton.LEFT, MouseButton.MIDDLE }) do
    controls.cube.onmousedown{ button = button, x = 40, y = 40 }
    controls.cube.onmousemove{ x = 62, y = 51 }
    controls.cube.onmouseup()
end

for tick = 1, 6 do
    tick_timer()
end

local function capture_camera()
    return { current_view.yaw, current_view.pitch, current_view.zoom, current_view.pan_x, current_view.pan_y }
end

local camera = capture_camera()
assert(camera[3] ~= 1 and camera[4] ~= 0 and camera[5] ~= 0)

local function verify_camera()
    for index, value in ipairs(capture_camera()) do
        assert(value == camera[index], "Style changed camera parameter " .. index)
    end
end

select_style("Classic Pixel")
verify_camera()
assert(render_size == 192 and not smooth_preview)
select_style("Game Perspective")
verify_camera()
assert(dialog.data.shading and not dialog.data.wireframe and render_size == 242)
select_style("Smooth")
verify_camera()
assert(smooth_preview and not dialog.data.shading)
controls.reset.onclick()
tick_timer()
assert(current_view.reverse_ew)
assert(current_view.zoom == 1 and current_view.pan_x == 0 and current_view.pan_y == 0)
assert(current_view.yaw == math.rad(38) and current_view.pitch == math.rad(28))
select_style("Game Perspective")
controls.cube.ondblclick()
tick_timer()
assert(current_view.zoom == 0.88 and current_view.yaw == math.rad(28) and current_view.pitch == math.rad(21))
print("PASS style changes preserve camera and manual resets restore style defaults")
controls.import.onclick()
tick_timer()
assert(app.sprite.id ~= sprite.id and preferences.layout == "Cross" and dialog.data.layout == "Cross")
app.sprite:close()
dialog:close()
sprite:close()
print("PASS brush, undo, redo, idle, custom UV binding")
