-- Batch mode has no windows. Substitute only the widgets and timer,
-- leaving the real editor documents, compositing and event listeners active.
local controls = {}
local tick_timer
local dialog = { data = {} }
local function register_control(_, options)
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
    assert(options.title == "Cube Preview v1.5.0")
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
preview.open_dialog(uv, renderer, preferences, bindings, function() end, "1.5.0", catalog)
assert(dialog.data.language == "English")
assert(dialog.data.layout == "Cross")
tick_timer()
tick_timer()
assert(renders == 1 and last_color == 0)
assert(smooth_preview)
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

select_style("Classic Pixel")
assert(render_size == 192 and not smooth_preview)
select_style("Game Perspective")
assert(dialog.data.shading and not dialog.data.wireframe and render_size == 242)
select_style("Smooth")
assert(smooth_preview and not dialog.data.shading)
dialog:close()
sprite:close()
print("PASS brush, undo, redo, idle, custom UV binding")
