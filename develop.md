# Adding a language

[简体中文](#添加语言) · [Back to the README](README.md)

1. Open [ui/languages.lua](ui/languages.lua). Copy the English entry and append it to the `languages` list. Keep English first and save the file as UTF-8.
2. Give the new entry a unique `code` and `name`, for example `code = "fr", name = "Français"`. The extension stores the code in preferences and displays the name in the language picker.
3. Translate the values. Keep field names, the order of placeholders such as `%s` and `%d`, and the order of options in each array. Missing top-level fields fall back to English. If you translate an array, provide every item.
4. Keep dropdown entries distinct and diagram labels short. The order of `faces` and `cross` is front, right, back, left, top, bottom. The order of `strip` is top, side, bottom. The export suffixes are fixed filenames and stay in English.

## Try the translation

Create a ZIP containing `package.json`, `extension.lua`, `LICENSE`, `core/` and `ui/` at the archive root. Rename the ZIP to `CubePreview.aseprite-extension`, install it in Aseprite and restart.

Choose the new language in **View → Cube Preview**. Check that labels fit and the language persists after reopening. Try a 64 × 48 canvas with **Cross**, then select **Top / Side / Bottom** to check the grid warning. Switch back to **Cross** and verify both suffix schemes in **Export Slices**.

## 添加语言

[返回中文使用说明](README.zh-CN.md)

1. 打开 [ui/languages.lua](ui/languages.lua)，复制英文条目，追加到 `languages` 列表末尾。保留英文为第一项，文件使用 UTF-8 编码。
2. 填写唯一的语言代码 `code` 和显示名称 `name`，例如 `code = "fr", name = "Français"`。插件通过代码保存语言偏好，在下拉框中显示名称。
3. 翻译字段值，保留字段名、`%s` 和 `%d` 等占位符的数量与顺序，以及各数组的选项顺序。缺少的顶层字段会回退到英文。若翻译某个数组，请填全所有选项。
4. 同一下拉框中的选项名称应各不相同，示意图文字尽量简短。`faces` 和 `cross` 依次对应前、右、后、左、顶、底，`strip` 依次对应顶、侧、底。导出文件的后缀固定使用英文。

### 验证翻译

把 `package.json`、`extension.lua`、`LICENSE`、`core/` 和 `ui/` 放在 ZIP 压缩包根目录，将压缩包改名为 `CubePreview.aseprite-extension`，安装后重启 Aseprite。

从「视图 → Cube Preview」打开预览，选择新语言。检查文字是否完整，重开窗口后语言是否保留。用 64 × 48 画布测试「十字展开」，再切到「顶侧底」检查尺寸提示。切回「十字展开」，打开「切片导出」，核对两套后缀方案。
