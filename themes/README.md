# 成品主题与工程源文件

本目录收录可直接导入 [Mousecape SwiftUI](https://github.com/sdmj76/Mousecape-swiftUI)（macOS 14+）使用的 `.cape` 鼠标指针主题，以及「大肥鱼」的完整工程配置、原图、15 枚透明 PNG 源包、Windows 光标与小红书宣传海报。

## macOS `.cape` 成品主题

| 主题名 | 文件 | 作者 | 光标标识数 |
| --- | --- | --- | --- |
| 大肥鱼 | [大肥鱼.cape](大肥鱼.cape) | Eser Tired | 36 |
| 薄荷猫 · 星糖 · 14-粗线表情包风 | [薄荷猫-星糖-14-粗线表情包风.cape](薄荷猫-星糖-14-粗线表情包风.cape) | Eser Tired | 36 |
| Gemini 娘 | [Gemini娘.cape](Gemini娘.cape) | Eser Tired | 36 |

## 「大肥鱼」完整工程与 PNG 源包（`themes/大肥鱼/`）

- [job.json](大肥鱼/job.json)：角色设定、配色、材质与主题配置
- [reference.jpg](大肥鱼/reference.jpg)：角色参考原图
- `input/12/`：母图（`master.jpg`）、表情与功能图集（`F/A/B.jpg`）、提示词（`*.txt`）及单格修订图（`fix/A2.jpg` 细杆文本、`fix/A5.jpg` 左上斜指手形）
- `透明图片/`：15 枚最终去背高清透明 PNG 源包（`01`–`15`）
- `windows-光标/`：11 枚 `.cur` + 4 枚 `.ani`（含 32/48/64/96 四档尺寸）及手动安装说明
- [套装预览.png](大肥鱼/套装预览.png) / [光标试用.html](大肥鱼/光标试用.html)：全套总览图与离线交互试用页
- `promo/`：Nano Banana 小红书封面与全套图鉴 / 动效分解海报

## 使用方法

- **macOS**：下载 `.cape` 文件拖入 **Mousecape SwiftUI** 主页，选中主题后点「应用」；恢复默认可在菜单栏选「文件 → 恢复系统默认光标」。
- **Windows**：下载 `themes/大肥鱼/windows-光标/` 中的 15 个 `.cur` / `.ani` 文件，按 `使用说明.txt` 在控制面板 → 鼠标 → 指针中替换并另存方案。
