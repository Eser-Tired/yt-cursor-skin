# YT 角色光标工坊

![胡桃扶着带有红金镶边的箭头](docs/images/cover.png)

给 Codex 一张角色或宠物照片，做出 **11 枚静态指针和 4 枚动态指针**。先在网页里试着点中红点，再导出 Mac 的 Mousecape 主题或 Windows 光标套装。

| 想做什么 | 从这里开始 |
| --- | --- |
| 用自己的照片做一套 | [在 Codex 中使用](#在-codex-中使用) · [在豆包工作中试用](#在豆包工作中试用) |
| 在 Mac 上试用或导出 | [构建 Mac 应用](#mac-preview) · [自动制作与指针映射](references/production.md#mac-workflow) |
| 安装 Windows 套装 | [试用、安装和还原](#cursor-preview) |
| 先看看效果 | [16 种画风对照](#选画风) · [四种动效](#cursor-motion) |

本页介绍 [Eser-Tired 的 codex/macos-mousecape 分支](https://github.com/Eser-Tired/yt-cursor-skin/tree/codex/macos-mousecape)。请从该分支获取源码和技能。上游的历史 Mac 版和技能发行包不包含本分支的整套主题导出功能。当前源码使用 [MIT 协议](LICENSE.txt)，历史发行包以随包许可为准。

**第一次制作**　先选一张轮廓清楚的照片，让助手做普通箭头。看清箭尖后再生成整套。制作需要能读图、生图和保存文件的助手，生图可能消耗你的模型额度。

<a id="cursor-motion"></a>

试用页提供 32、48、64、96 像素四档尺寸。下面的箭头从角色的披肩和镜框取了红金镶边。换成自己的宠物，也可以让尾巴上的环纹沿着箭杆延伸。

![帮助选择、后台运行、忙碌和精确选择的四种动态效果](docs/images/motion.gif)

## Windows 成品怎么用

拿到成品套装后，解压并双击 `光标试用.html`。用箭尖点红点，再切到「忙碌」看动画。完整 Windows 包中的 `一键安装.exe` 和 `一键还原.exe` 用来切换与恢复系统方案。安装程序未签名，请先阅读[安装说明](#cursor-preview)。

<a id="mac-preview"></a>

## Mac 试用与导出

**制作和导出**需要 Apple 芯片 Mac 和 macOS 13 或更高版本。**系统级应用与恢复**由独立的 [Mousecape SwiftUI](https://github.com/sdmj76/Mousecape-swiftUI/blob/main/docs/README_zh.md) 负责，该项目要求 macOS 14 或更高版本。macOS 13 可以在工坊中预览、校准和保存主题。

### 从源码构建

在装有 Xcode 命令行工具的 Mac 上，用终端进入准备存放源码的目录。已有该分支源码时，直接在仓库根目录运行最后两行。

```sh
git clone --branch codex/macos-mousecape --single-branch https://github.com/Eser-Tired/yt-cursor-skin.git
cd yt-cursor-skin
bash macos/build.sh "$PWD/build/mac" &&
open "$PWD/build/mac/YT-Cursor.app"
```

构建会生成 `YT-Cursor.app` 和应用压缩包 `yt-cursor-skin-mac-arm64.zip`。再次构建请换用新的输出目录，保留旧版应用。应用仅做本机临时签名，未经 Apple 公证。若系统限制打开，请遵循设备安全策略。

### 用四张图做整套主题

1. 打开应用，点「离线工坊」。在浏览器里填写角色和皮肤，选择画风，依次载入普通箭头、动作表情、功能图标和缩放箭头。后三张各为两列三行，详见[图稿规格](references/production.md#逐张出图)。
2. 点「制作光标套装」，检查预览后点「下载试用页」。浏览器里的「下载光标 ZIP」用于 Windows。已有这套工坊生成的试用 HTML 时，可以直接进入下一步。
3. 回到应用，点「导入图片或试用页…」，选中下载的试用 HTML。用「画风」和「指针」切换，在左图点击实际落点，把鼠标移到右侧靶点上试用。「恢复原始热点」只重置当前项。切换时会保留本次导入的各项调整，重新导入或退出前请先导出。
4. 点「导出整套主题…」保存当前画风的 `.cape`。标准试用页的 15 项均可预览，其中 13 项映射到 36 个 Mac 指针标识。帮助选择、后台运行、忙碌和精确选择各保留 12 帧及原速。每枚指针为 48 点，含 48 和 96 像素两套图像。[查看完整映射](references/production.md#mac-mapping)

**只换默认箭头**时，从试用页选中任一项，点「将当前指针导出为箭头…」，动画也会保留。手写输入和候选选择缺少直接对应的 Mac 用途，仅支持这样单独导出。只有一张透明 PNG 时，可直接导入、校准，点「导出箭头 .cape…」保存单枚静态箭头。

### 在 Mousecape SwiftUI 中应用和恢复

工坊只在窗口内试用，不安装 Mousecape，也不修改系统光标。需要全局使用时，由你将 `.cape` 拖到 Mousecape SwiftUI 主页，选中导入的主题并点右上角对勾「应用」。要恢复系统默认指针，在它的菜单栏选择「文件 → 恢复系统默认光标」。若想换回之前的自定义主题，请保留并重新应用它。[Mousecape SwiftUI 中文说明](https://github.com/sdmj76/Mousecape-swiftUI/blob/main/docs/README_zh.md)

不同系统、应用和 Mousecape 设置会影响指针显示和动画。文件验证无法代替在你的设备上实际应用和恢复。工坊的多状态设计参考了 [kaomei/mouse-pointer-theme-maker](https://github.com/kaomei/mouse-pointer-theme-maker)，本分支的 Swift 导出器独立实现。

## 在 Codex 中使用

在 Codex 里发下面这句话，安装后重新打开 Codex。

> 请从 https://github.com/Eser-Tired/yt-cursor-skin/tree/codex/macos-mousecape 获取该分支的完整技能源码，核对 SKILL.md、脚本和资源后，安装到我的全局技能目录 yt-cursor-skin。若已有同名技能，先告诉我本地版本和改动，保留原文件。

也可以手动复制该分支的干净源码目录，命名为 `yt-cursor-skin`，放入 Mac 的 `~/.codex/skills/` 或 Windows 的 `%USERPROFILE%\.codex\skills\`。确认 `SKILL.md` 位于技能目录第一层，保留 `agents`、`assets`、`macos`、`references`、`scripts` 和许可文件。新开对话，附上参考图，注明目标平台。

> $yt-cursor-skin 用附件里的小熊猫做一套「林间邮差」Mac 鼠标指针，选 05 十字绣布贴风，把尾巴上的环纹做成箭杆的绣边。请交付试用页和 .cape，不应用到系统。

已有图稿时也可以用 [Node 批量打包或离线页加命令行导出](references/production.md#mac-workflow)。页面里的角色仅供演示，制作时请带上自己的参考图。

## 在豆包工作中试用

1. 将上面的 `yt-cursor-skin` 技能源码文件夹压缩成 ZIP，排除 .git、个人工程和构建产物。在个人版豆包桌面端打开「豆包工作」，进入「插件·技能」，找到添加或上传技能的入口。
2. 选择刚才压缩的 ZIP。如果客户端要求选择文件夹，先解压，再选直接包含 `SKILL.md` 的 `yt-cursor-skin` 文件夹。
3. 新建工作任务，选择「本地电脑」，附上能看清脸、服装和配饰的参考图。把下面这句话里的角色、服装和画风换成你喜欢的就行。

> 请用 yt-cursor-skin，按附件给《原神》胡桃做一套「宿雪桃红」Windows 光标，选 12 日系赛璐璐。箭头也要有红披肩和金色镜框的特点。先给我试用页和光标文件，暂时不安装。

上游已在 Windows 本地验证光标导出和宣传图制作。豆包个人版从导入到出图的完整流程仍待实测，入口和执行权限可能随客户端版本变化。只有生图能力的助手可以画图稿，导出光标还需要读写文件和运行制作工具的能力。

## 选画风

同一个神里绫华「花时来信」，换一种画法，箭头的质感也会变。喜欢纸张的层次可以选 **02 剪纸浮雕风**，想要通透的金边可以选 **10 压花琉璃风**。直接发画风名或编号就行，多选会分别做成独立套装。

[![神里绫华「花时来信」16 种画风对照图，按行从左到右依次为 01 至 16](docs/images/styles.png)](docs/images/styles.png)

| 编号 | 画风 | 箭头和功能符号怎么画 |
| --- | --- | --- |
| 01 | 水彩贴纸风 | 水彩叠染配模切白边，箭尖用干笔收锋 |
| 02 | 剪纸浮雕风 | 错层纸边沿折角露出，纸层内侧留窄阴影 |
| 03 | 浮世绘动漫风 | 木版墨线配动漫神态，标志用刀刻留白 |
| 04 | 孔版复古漫画风 | 双色叠印配漫画网点，细杆保持实色 |
| 05 | 十字绣布贴风 | 交叉针脚铺色，整圈锁边勾出布贴 |
| 06 | 黑光霓虹徽章风 | 荧光内沿配徽章切面，亮光收在轮廓内 |
| 07 | 油画软陶风 | 用厚涂表现软陶体积，箭面饱满有棱角 |
| 08 | 涂鸦潮玩风 | 喷绘色块配亮面玩具，色带随轮廓转折 |
| 09 | 铅笔淡彩绘本风 | 铅笔勾线配薄彩，短排线落在宽边内 |
| 10 | 压花琉璃风 | 压印纹样封入琉璃，短弧高光提亮包边 |
| 11 | 柔粉彩贴纸风 | 柔和双色滚边、短高光 |
| 12 | 日系赛璐璐 | 深轮廓、硬边切面和反光 |
| 13 | 奶油手绘风 | 铅笔边线、内部蜡笔纹理 |
| 14 | 粗线表情包风 | 粗色带、饱满的单色徽记 |
| 15 | 像素风 | 阶梯轮廓和像素嵌线 |
| 16 | 极简团子风 | 一条色边和精简几何图案 |

**用过旧版的朋友请留意**，v2.0.0 起编号和上图一致。旧版的「02 日系赛璐璐」现在是「12 日系赛璐璐」。照着旧教程做时，直接写画风名最方便。已有工程请看[旧编号换算](references/production.md#旧工程的编号)。

01–10 的绘画媒介参考了 Midjourney 官方的 [Art of Prompting](https://docs.midjourney.com/hc/en-us/articles/32835253061645-Art-of-Prompting)。中文名、融合方式和光标提示词由本项目设计，使用时无需 Midjourney 账号。

<a id="cursor-preview"></a>

## Windows 试用、安装和还原光标

解压做好的光标套装，打开 `光标试用.html`。选一枚指针，把鼠标移进试用区，试着点中红点。下图选了 96 像素的手写指针，点击位置就在钢笔尖。试用页只在当前网页生效。

![胡桃主题离线试用页，包含 15 枚光标、尺寸选择和点击测试区](docs/images/tryout.png)

- **安装**时，在 Windows 完整版的画风文件夹里双击 `一键安装.exe`，只改当前用户的 15 项光标设置。
- **还原**时，双击 `一键还原.exe`。即使连续换过几套，也会恢复到首次安装前的设置。备份只记录路径，请保留原有自定义光标文件。

安装程序由本机编译，未签名。备份与安装副本保存在 `%LOCALAPPDATA%\YT-Cursor-Skin\v1`。如果设备限制运行未签名程序，可按[使用说明](assets/使用说明.txt)手动切换。

## 可选的小红书宣传图

Windows 光标做好后，助手会问你要不要做宣传图。确认后，它会用这套光标和实际动画帧做三张 **1200 × 1600** 竖图，单独打包，不会自动发布。

下面是胡桃「宿雪桃红」的日系赛璐璐套装。点击任一张查看原图。

| 主题封面 | 15 枚指针图鉴 | 4 组动效分解 |
| :---: | :---: | :---: |
| [![胡桃扶着红金镶边箭头的主题封面](docs/images/promo-cover.png)](docs/images/promo-cover.png) | [![胡桃全套指针，星标标出四枚动态指针](docs/images/promo-catalog.png)](docs/images/promo-catalog.png) | [![四组动态指针，每组截取三个实际动画帧](docs/images/promo-motion.png)](docs/images/promo-motion.png) |

保留了制作工程，也可以稍后[补做宣传图](references/production.md#小红书宣传图)。在原来的任务里说一句就行。

> 请用刚才那套光标补做小红书封面、全套图鉴和动效分解，单独打包给我。

## 制作环境

- **Mac 版**可从[源码构建](#mac-preview)。导出已有试用页或单张 PNG 无需 Node.js 或 Python。
- **Windows 10 / 11 完整版**需要助手能执行本地命令，系统有 .NET Framework 编译器和 Edge 或 Chrome。无需另外安装 Node.js 或 Python。
- **离线浏览器版**适合本地命令受限的情况。打开助手交付的导出页下载 ZIP，或用 `assets/studio.html` 载入四张图稿。Windows 在鼠标属性里手动应用，Mac 下载试用页后交给本分支的应用导出。
- **已有 Node.js 环境**可用 `scripts/kit.cjs`。依赖、图稿规格和校验步骤见[制作与验收](references/production.md)。

## 使用与分享

这个项目采用 [MIT 协议](LICENSE.txt)，你可以免费使用、修改，也可以用它接单赚钱。

如果它真的帮你赚到了钱，欢迎回来告诉我一声。我也挺想知道，大家用它做出了什么有意思的东西。

如果觉得好用，欢迎给项目点个 Star。

## 素材与第三方权利

示例中的胡桃与神里绫华为《原神》角色，角色版权归米哈游所有。本许可不授予这些角色或其他第三方素材的使用权。

---

想学 AI，欢迎来社群一起做项目。想聊工具开发或企业培训，可以加微信 `TQwendao`（云途本人）。

<p align="center"><a href="https://www.yuntuagi.cn/learning"><picture><source media="(max-width: 740px)" srcset="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/study-small.png"><img src="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/study.png" width="24%" alt="免费AI学习"></picture></a> <a href="https://www.yuntuagi.cn/software/skills"><picture><source media="(max-width: 740px)" srcset="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/download-small.png"><img src="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/download.png" width="24%" alt="开源项目下载"></picture></a> <a href="https://www.yuntuagi.cn/enterprise?tab=services"><picture><source media="(max-width: 740px)" srcset="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/services-small.png"><img src="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/services.png" width="24%" alt="企业服务"></picture></a> <a href="https://www.yuntuagi.cn/community"><picture><source media="(max-width: 740px)" srcset="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/join-small.png"><img src="https://raw.githubusercontent.com/YuntuTech/.github/main/profile/links/join.png" width="24%" alt="加入云途"></picture></a></p>
