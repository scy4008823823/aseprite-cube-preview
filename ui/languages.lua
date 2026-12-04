-- Add a locale to this list. Keep option arrays in the same order as
-- English. Missing entries inherit the English wording.
local languages = {
    {
        code = "en", name = "English",
        language = "Language", style = "Style", layout = "Layout", background = "Background",
        spin = "Auto Rotate", wireframe = "Wireframe", reset = "Reset View",
        shading = "Shading", checker = "Checkerboard",
        bind = "Bind Selection", unbind = "Clear Face",
        styles = { "Smooth", "Classic Pixel", "Game Perspective" },
        layouts = { "Cross", "Repeat", "Top / Side / Bottom", "Custom" },
        faces = { "Front", "Right", "Back", "Left", "Top", "Bottom" },
        cross = { "F", "R", "Bk", "L", "T", "B" }, strip = { "T", "S", "B" }, all = "All",
        open = "Open a sprite", select = "Select a region first", outside = "Selection outside canvas",
        invalid = "Use a %d x %d grid", bound = "%d/6 bound", size = "%d x %d px / face",
        region = "%s  %d x %d px"
    },
    {
        code = "zh-CN", name = "简体中文",
        language = "语言", style = "风格", layout = "布局", background = "底色",
        spin = "自动旋转", wireframe = "线框模式", reset = "重置视角",
        shading = "明暗", checker = "棋盘格",
        bind = "绑定选区", unbind = "清除该面",
        styles = { "平滑", "经典像素", "游戏透视" },
        layouts = { "十字展开", "单面重复", "顶侧底", "自定义" },
        faces = { "前", "右", "后", "左", "顶", "底" },
        cross = { "前", "右", "后", "左", "顶", "底" }, strip = { "顶", "侧", "底" }, all = "全部",
        open = "请打开画布", select = "请先框选区域", outside = "选区超出画布",
        invalid = "画布需等分为 %d × %d 格", bound = "已绑定 %d/6 面", size = "每面 %d × %d px",
        region = "%s面  %d × %d px"
    }
}

local english = languages[1]
local catalog = { names = {}, styles = english.styles }
for index, locale in ipairs(languages) do
    catalog.names[index] = locale.name

    if locale ~= english then
        setmetatable(locale, { __index = english })
    end
end

function catalog.get_locale(language_code)
    for _, locale in ipairs(languages) do
        if locale.code == language_code or locale.name == language_code then
            return locale
        end
    end
end

function catalog.get_index(options, option)
    for index, value in ipairs(options) do
        if value == option then
            return index
        end
    end
end

return catalog
