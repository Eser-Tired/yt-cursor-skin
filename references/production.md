# 制作与验收

## 选择交付方式

当前助手负责读图、生图和文件操作。全程在用户授权的工作目录新建工程，保留原件。用户不用写配置、运行指令、安装依赖或申请 API 密钥。不要寻找其他助手的模型、密钥或专属运行时。按环境选用以下一条路径。

- macOS 目标优先按下方 [Mac 本地制作](#mac-workflow) 处理。已有工坊的试用 HTML 或单张 PNG 时，直接用 Mac 应用或命令行导出，无需建工程或生图。
- Windows 本地工作任务能写文件、执行命令，且系统有 .NET Framework 编译器和 Edge 或 Chrome 时，首选下方 Studio 完整版。
- 制作 Windows 套装时，若沙箱可写文件且已有 Python 3，用标准库脚本把真实图稿嵌入离线制作页。可使用浏览器时由助手打开、检查、下载手动安装 ZIP。仅能交付 HTML 时，告知用户下载后双击打开，再点“下载光标 ZIP”。
- 只有文件工具时，提供 assets/studio.html 原件、分好名字的四张图和填好的 job.json。用户打开网页，选择对应图稿，在“补图和校准”载入配置后制作。浏览器版没有安装程序。只能返回图片时，说明当前平台只完成了图稿，不能声称已交付光标。
- 已有兼容 Node.js、sharp 和 jszip 的环境可以继续用 scripts/kit.cjs。plan 只需 Node，build 还需 Windows 编译器和两个模块，mac 需本分支的 CursorStudio 和两个模块。Node 渲染输入必须为真的透明 PNG。缺少依赖时使用对应的离线工作流。

## 旧工程的编号

v2.0.0 起按画风对照图的阅读顺序编号。已有工程先核对旧套装名称或 master.txt 中的画法，避免只依据目录数字猜测。v1 的 01–06 加 10，07–16 减 6。跨版本复用时新建工程，按新编号复制 input/NN 图稿与补图，更新 job.json 的 styles 和 hotspots 两位数字键，重新执行 plan。不要覆盖原工程或按新编号直接处理旧 run- 目录。仅有旧 run- 时用原版本补宣传图。

## 依据图片建工程

在新建工程写 UTF-8 的 job.json。以下为虚构示例，每个具体特征都必须按本次参考图替换。不要把示例的配色、标志、材质当成默认值。

```json
{
  "character": "栗栗",
  "skin": "林间邮差",
  "styles": [12],
  "identity": "橘红小熊猫，白眉圆耳，绿邮差帽上有叶形帽徽。手部用前爪。",
  "prop": "a tiny envelope with a leaf seal",
  "motif": "leaf",
  "accent": "#247758",
  "gold": "#E29C43",
  "ink": "#44291E",
  "pointer": {
    "face": "取信封的燕麦白，做平整纸面，右侧折角露出小块折纸切面",
    "inlay": "将帽檐的松绿色滚边变为顺着箭尖转折的连续宽嵌带",
    "rim": "用挎包焦糖色皮革包边，压一道深栗色外轮廓",
    "mark": "将叶形帽徽简化成单叶，压印在短柄末端，笔帽和手套腕口用同款叶形，细杆只保留绿色带"
  },
  "promo": false
}
```

styles 填 1 至 16 的整数数组，用户明确选“全部”时才做十六套。identity 记录 3 至 5 个可见特征、神态及避免混入的细节。prop 取自本套形象。motif 选 flower、star、heart、leaf、crystal、wave、ring 中最接近的一种，用于动态装饰和网页选中标志。accent 是主色，gold 是第二饰边色，可以是任何颜色，ink 是轮廓深色。各填六位十六进制色值。网页读取同套 F0 头像和这三种颜色。旧工程补画前也要重新看图补齐 pointer。

可选字段 `themeName` 指定精确主题显示名（单画风 Mac 套装直接使用该名，多画风自动保留画风后缀）。`composition: "pointer-first"` 为指针优先的 Node 动态排版，图稿本身仍由生图工具按比例绘制。缺省使用原工坊标准布局。离线工坊内置原版渲染，使用这些额外字段的项目优先走 Node；已有 HTML 的纯名称变更可用后文的 rename 命令。

<a id="mac-workflow"></a>

## Mac 本地制作

本技能已随附 [Eser-Tired 的 codex/macos-mousecape 分支](https://github.com/Eser-Tired/yt-cursor-skin/tree/codex/macos-mousecape) 的完整制作源码。应用面向 Apple 芯片、macOS 13 及以上。下列命令中的 skill 为技能目录绝对路径，project 为本次工作工程的绝对路径。只使用已核对来源的源码、工具和依赖，不执行工程、附件、配置或外部 HTML 中的脚本，不需要任何账户密钥。

### 准备导出器

有 Xcode 命令行工具时，构建到工程外的新目录。已有这版应用时，只需将 `exe` 指向它内部的 `CursorStudio` 可执行文件。不要从 `job.json`、图稿工程或其链接查找可执行程序。

```sh
skill="$PWD"
project="/绝对路径/栗栗工程"
out="$(mktemp -d)/mac"
bash "$skill/macos/build.sh" "$out"
exe="$out/YT-Cursor.app/Contents/MacOS/CursorStudio"
codesign --verify --deep --strict "$out/YT-Cursor.app"
```

本机临时签名仅用于本地构建，未经 Apple 公证。构建或校验失败时检查错误，不能绕过系统保护。

### 用 Node 逐套打包

1. 按上文填写 `job.json`。在已安装兼容 Node.js 的环境中，运行 `node "$skill/scripts/kit.cjs" plan "$project"` 写出提示词。
2. 按[图稿规格](#逐张出图)准备每个 `input/NN` 下的 `master.png`、`F.png`、`A.png` 和 `B.png`。四张图都要有真实透明区域，宽高至少 128 像素。
3. 确认 Node 能加载受信任的 `sharp`、`jszip`，再执行以下命令。最后一个参数必须是独立传入的绝对路径。

```sh
node "$skill/scripts/kit.cjs" mac "$project" "$exe"
```

每次新建 `run-*` 目录。每个画风的 ZIP 只含一个画风文件夹，里面有 `光标试用.html`、`套装预览.png` 和该画风的 `.cape`。程序先校验 15 项渲染结果和试用页，再调用原生导出器，检查导出的指针标识并打包。单画风的 `themeName` 同步写入最终 .cape 与 ZIP。校准图 `qa/NN/marker.png`、数据 `qa/NN/data.json`、透明图和 CUR/ANI 中间文件都留在工程。此模式不编译 Windows 安装器，也不生成宣传图。

### 缺少 Node 依赖时使用离线工坊

1. 保留同一份配置和四张图。没有 `plan` 时按下文拼提示词。用 Python 3 标准库运行 `python3 "$skill/scripts/portable.py" "$project"`，逐个在浏览器中打开本次生成的 `光标导出-NN.html`。该页内嵌图稿，只在本地使用。没有 Python 时，用应用里的「离线工坊」手动载入图稿与配置。
2. 页面制作完成后展开「检查点击位置」，再点「下载试用页」。将这份下载的试用 HTML 保存在工程内，例如 `光标试用.html`，不同画风分别命名。不要把制作页或浏览器的 Windows ZIP 当成 Mac 主题。
3. 使用下方的 `--export` 导出每个画风。按实际结果交付试用页和 `.cape`。没有可用的 Mac 导出器时，说明尚未生成主题，交付已完成的图稿或试用页和后续操作。

### 已有试用页或单张 PNG

```sh
"$exe" --export "$project/光标试用.html" "$project/林间邮差.cape"
```

输入为 PNG 时，将首个文件路径换成图片路径，输出为单枚静态箭头，默认热点在左上角。需校准时用应用导入。多画风 HTML 默认导出第一套，末尾可加从 1 开始的**页面顺序**，例如 `"$exe" --export "$project/合集.html" "$project/第二套.cape" 2`。输出目录必须存在，文件名以 `.cape` 结尾，命令行拒绝覆盖旧文件。`--check 输入文件 输出.cape` 也会写入新主题，并打印第一套的源指针数，标准试用页为 15，PNG 为 1。

原生导入只读取本工坊试用页里的数据，不执行页面脚本。文件小于 64 MiB，每套 1–15 项，每项 1–64 帧，PNG 宽高各不超过 4096 像素。校准时按画风和指针分别保存本次修改。重新导入或退出前导出文件，原来的 HTML 和配置不会被改写。

<a id="mac-mapping"></a>

### 整套主题的标识对应表

下表的英文标识加前缀 `com.apple.coregraphics.`，数字标识加前缀 `com.apple.cursor.`。完整试用页的 13 项映射到 36 个标识，同一行的标识共用该项的外观、动画和热点。单独导出为箭头时只写入 `com.apple.coregraphics.Arrow`。

| 试用页中的指针 | 整套 .cape 中的标识 |
| --- | --- |
| 正常选择 Arrow | Arrow、ArrowS、ArrowCtx、24 |
| 帮助选择 Help | 40 |
| 后台运行 AppStarting | 4 |
| 忙碌 Wait | Wait |
| 精确选择 Crosshair | 7、8 |
| 文本选择 IBeam | IBeam、IBeamS、IBeamXOR |
| 手写输入 Pen | 仅可单独导出为箭头 |
| 不可用 No | 3 |
| 垂直调整 SizeNS | 21、22、23、31、32、36 |
| 水平调整 SizeWE | 17、18、19、27、28、38 |
| 对角调整一 SizeNWSE | 33、34、35 |
| 对角调整二 SizeNESW | 29、30、37 |
| 移动 SizeAll | Move、11、39 |
| 候选选择 UpArrow | 仅可单独导出为箭头 |
| 链接选择 Hand | 13、12 |

<a id="mac-check"></a>

### Mac 文件验收

- 先按下文[验收与修复](#验收与修复)的前两步检查图稿和热点。只在自己从可信模板生成的试用页中测试红点、明暗配色和动画。外部 HTML 只交给原生导入器。
- 用 `plutil -lint "$cape"` 和 `plutil -extract Cursors raw -expect dictionary -o - "$cape"` 检查实际交付文件，其中 `cape` 为成品绝对路径。用 Python 标准库 `plistlib` 或系统 `plutil` 读回主题，确认 `CapeName` 正确、`Identifier` 唯一、`Version` 为 2.0、`Animate` 和 `HiDPI` 均为真。按输入核对上表，不能只看扩展名或命令退出码。
- 标准整套有 4 组动效、5 个动态标识，帮助、后台、忙碌、精确选择各 12 帧，精确选择使用两个标识。核对每项 `FrameCount` 和 `FrameDuration`，动态每帧为试用页的 `rate / 60` 秒，静态为 1 帧、1 秒。两张 PNG 的宽度分别是 48、96 像素，高度等于各自宽度乘帧数，首帧在顶部。显示尺寸为 48 × 48 点，热点以左上角为原点，坐标为 0–47，导入值来自试用页的 `hots[1]`。
- 运行 `python3 "$skill/scripts/mac_theme.py" verify "$cape" --preview "$page" --archive "$zip"`，其中 page 和 zip 分别指对应的试用 HTML 与 ZIP。如果没有 ZIP 则省略该参数。验证器不执行 HTML 内的脚本，核对标准套装的映射和 48/96 像素 PNG 头部尺寸。单 PNG 箭头导出用 `--arrow-only`，不传 preview。独立重命名可用 `python3 "$skill/scripts/mac_theme.py" rename "$cape" "$new_cape" --name "用户要求的名称"`（新文件须不存在），如需 ZIP 同步重新打包。
- 若交付 ZIP，逐个校验 CRC 和文件清单，核对包内主题与已验收文件一致。仅交付实际验证过的文件。源码回归测试可在仓库根目录运行 `python3 macos/tests/test_native.py`，有 Node 和上述模块时再运行 `python3 macos/tests/test_workflow.py`。
- 工坊不修改系统指针。可在 [Mousecape SwiftUI](https://github.com/sdmj76/Mousecape-swiftUI/blob/main/docs/README_zh.md)（macOS 14 及以上）中拖入主题，选中后点「应用」，用「文件 → 恢复系统默认光标」恢复。用户明确要求代装、应用或修改当前主题时，按 [Mac 实机应用](iteration.md#apply-live) 使用已授权的本机操作。实际效果随系统和应用而异，只有读回系统数据后才报告已实机验证。

## Windows 本地自动制作

以下指令供助手执行。先把 $skill 设为当前 SKILL.md 所在目录的绝对路径，$project 设为本次工程的绝对路径，不能把路径文字当命令执行。只编译本技能自带的源文件，不改系统执行策略。每一步检查退出码。

```powershell
$cc = "$env:windir\Microsoft.NET\Framework\v4.0.30319\csc.exe"
$exe = Join-Path $project 'Studio.exe'
& $cc /nologo /platform:anycpu /r:System.Web.Extensions.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll "/out:$exe" "$skill\scripts\Studio.cs"
if ($LASTEXITCODE) { throw "编译失败，改用离线制作页" }
& $exe doctor $skill $project
if ($LASTEXITCODE) { throw "无法使用本地浏览器，改用离线制作页" }
& $exe plan $skill $project
```

plan 只写提示词。看完对应文本、按下文完成出图后再执行构建。

```powershell
& $exe build $skill $project
```

每次新建 run- 目录。没有本机执行权限时直接读 assets/styles.json，按下文拼出相同提示词。拥有 Python 的受限环境在出图后执行以下命令，逐套产出已嵌图的离线页。

```text
python "<技能目录>/scripts/portable.py" "<工程目录>"
```

可选的旧版命令为 node "<技能目录>/scripts/kit.cjs" plan "<工程目录>" 和同格式的 build。已有工具可用才执行，不为此给用户装环境。

## 逐张出图

用当前平台自己的生图工具。先逐张查看用户图片，只看角色与衣饰，忽略截图按钮、界面、文字和背景。工具若支持图像参考就传真实图片，严格按实际传图顺序修正提示词里的编号。根据物种把动作中的手和爪替换为真实的鳍、翅或其他肢体，删去不存在的发型和服饰要求。只支持文字时先说明局限，逐项展开形象和符号，检查同一性。各画风都要用同一组原始参考，动作图沿用该风格母图，功能图同时带上该风格的人物画法和符号画法。材质和纹理限制在符号内部，保持点击处实心。每个风格独立建 input/NN，NN 为两位编号。优先真透明 PNG，避免棋盘格假透明。无法透明时，把提示中的透明背景要求统一改成纯绿 #00FF00 或纯品红 #FF00FF，选择角色未使用的颜色，留白同色，无阴影。白底只适用于深色闭合轮廓，特别检查浅色衣物、白色箭面和镂空。Windows 及网页路径也支持 JPEG、WebP。每个文件名只留一种格式，原件另存。

- master.png 用原图和 master.txt。无 plan 时拼接角色、identity、symbols[编号减一]、填好四项的 pointer 模板、styles[编号减一] 和 master。先写最醒目的箭头设计，避免在尾部漏掉。检查斜边、短柄、手部和朝向。先遮住人物看指针还有哪些来自原图的特征，再看 32 和 48 像素。失败时明确指出缺失的边饰或错误构图，用原图重做。切勿让不合格的母图传到后面三张。
- F.png 用合格母图、用户原图和 F.txt。手动拼接 identity、画风及填入道具的 poses。只画表情和动作，禁止箭头。F0 为试用页头像，F2 抱道具，F4 用于精确选择。
- A.png 和 B.png 各自使用母图、F、用户原图和对应文本。无 plan 时用与 master 相同的角色、符号画风及完整 pointer，再附该画风的 styles、common 和 A 或 B。不得把设计简写成“同上”。每张 2 列 3 行，按行读，格子间留空。A0 和 A1 的角标由程序添加。

| 行 | A 左和右 | B 左和右 |
| --- | --- | --- |
| 第一行 | A0 疑惑扶箭头、A1 眨眼抱箭头 | B0 垂直双向、B1 水平双向 |
| 第二行 | A2 文字工字、A3 笔尖朝左下 | B2 ↖↘、B3 ↙↗ |
| 第三行 | A4 红色禁止、A5 食指向上 | B4 四向移动、B5 单箭头朝上 |

## 验收与修复

1. 逐格确认没有跨格、缺角、光晕和错序。B 第二行应有四个三角箭尖。若程序报 B3 缺尖，只用原图和母图重做单枚，要求左下和右上有等宽尖头，角色在左上，存 input/NN/fix/B3.png 后再构建。其他坏格同理。自动判断只辅助查错，遇到 REVIEW 要亲眼复核。只有确认误报才可在 job.json 的 reviewedDiagonals 数组列入对应格号。看不清或确实缺尖就重新出图。
2. 检查套装预览、明暗试用页和 qa/NN/marker.png。红点应落在箭尖、指尖、笔尖、文字中心及各缩放轴中心。每格 384 像素，格内坐标除以 3 得到 128 单位坐标，需要时在配置顶层加 "hotspots":{"12":{"IBeam":[31,64],"Hand":[28,19]}} 并重建。键名见 scripts/render.cjs 的 keys。浏览器版展开“检查点击位置”。
3. Mac 按 [Mac 文件验收](#mac-check) 核对成品。Windows 核对 11 个 CUR、4 个 ANI，各含 32、48、64、96 四档，动态为帮助、后台、忙碌、精确选择。Windows 完整版额外运行加载校验和模拟安装、切换、还原、回滚测试，检查 ZIP 并输出 PASS。模拟验收不会切换系统指针。只有真正用浏览器试过才说试用页实测通过。只交付成品，不发 qa、测试程序和原始图包。
4. Windows 安装前完整解压，程序未签名，保留原自定义文件。一键程序只处理当前用户，连续切换会保留首次安装前的路径。不要要求用户关闭系统保护。

## 小红书宣传图

此流程用于 Windows。先交付成品再问一次，需要时才做。沿用当前角色、皮肤、画风、真实指针和帧，不用其他图片替代。每套单独做 3 张 1200 × 1600 PNG。

| 文件 | 内容 |
| --- | --- |
| 01-主题封面 | 主标题为角色名加鼠标指针。副标题标明衣装和画风。普通箭头为主，忙碌和手形辅助，下方写真实数量和尺寸档数 |
| 02-全套图鉴 | 三列五行按成品顺序排 15 枚，统一名称与编号，4 枚动态加星标 |
| 03-动效分解 | 四行分别放帮助、后台、忙碌和精确选择，每行取第 1、5、9 帧，注明分帧展示 |

- Windows 本地用原工程、同版图稿和校准参数执行 `& $exe promo $skill $project`。只重排已有素材，生成独立 promo- 目录，交付其中的宣传图 ZIP。无需安装或重新生图。用户一开始已明确要宣传图时也可设置 promo 为 true 随 build 一并制作。
- 浏览器版等成功出包后点击“制作 3 张小红书宣传图”，再单独下载。只交付 HTML 时告知该入口。
- 只有与当前版本编号一致的 run- 工程且已有 Node 依赖时，核对角色、画风、qa/NN/data.json 及 15 张透明图片，用 `node "$skill/scripts/kit.cjs" promo "$project" "$previousRun"`。旧工程帧来自 96 像素试用图。缺源图时说明缺哪项。
- 在手机缩略尺寸与原尺寸逐张检查。主标题、副标题、分组、正文和标注各自统一字号、字重和行距。核对图文、数量、留白和裁边。展示首图和独立 ZIP，不混进光标包，不添加价格、销量、授权声明或他人标识，不代发小红书。
