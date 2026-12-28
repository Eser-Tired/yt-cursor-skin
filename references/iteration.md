# 角色光标迭代与实机操作

## 先找实际版本

从用户指定的项目、既有产物或本机已安装主题定位当前版本，优先找到对应的 `job.json`、`input/NN` 图稿、最新通过验证的 run 目录、试用页和 .cape。先复制版本到本次工作区，保留原件以便比较、回滚。实际工作区和已安装标识以现场读取为准。

- 只改显示名称时，直接修改 CapeName 并验证指针字典完全一致。离线文件可用 `scripts/mac_theme.py rename`。
- 只改单一指针时，优先编辑原角色的对应单格，保持造型、配色、视角、细节和人物比例。图稿修订放在 `input/NN/fix`，更新原工程对应的热点后重建。
- 已有主题没有源工程时，可从已有 .cape 中提取对应 Representations，按帧拆成透明 PNG 或从 YT 试用页提取对应角色数据，编辑后导出。若无法重建其他原图，原样保留它们的字典与帧图，替换目标角色的所有别名即可。可用 `mousecloak export`（已安装 Mousecape 时）提取图像，或者 Python plistlib 读取二进制 PNG。每个动作的两个尺寸与全部帧一同处理。
- 不从旧主题推断新用户同意应用系统设置。授权范围以当前请求与会话为准。

## 图稿与操作性

以用户提出的外观为准。人物陪伴型光标可以用以下起始比例，再按 48 点显示效果调整。

- 正常选择的母图是经典斜向左上箭头，箭头占宽约 65% 或高约 80%，人物高约 55–60%，位置在箭头下方偏右。箭尖必须在清楚的上左边缘。角色手抓箭柄，服装配色、特征徽记延续到箭头。
- A0 帮助和 A1 后台的箭头与母图造型一致，改变表情。为程序添加的动态角标留出空位。若用户选择 `composition: "pointer-first"`，渲染器将角标放到角色上方，减小忙碌/精确选择的人物占位。A0/A1 图稿也须配合留白。
- A2 文本选择的中央 I-beam 细直且不被饰件加粗。用户要求变细时，保持同一中轴与基本高度，将中央宽度减到原先约 35–50%，上下横杠仍可辨认，将较大的徽记移至横杠。热点在竖杆中点。根据用户要求可再次调整。
- A5 链接选择可采用经典向上手指，也可采用 45° 左上斜指。用户要求左上时旋转手和袖口，角色仍直立，并将真实热点放到最靠左上方的食指指尖，别使用原有向上的热点。
- B2/B3 两种斜向缩放各有两个明确的三角箭尖，中心在箭杆中轴；紫色实色箭杆可能让自动检测的浅色轴判断误报。先亲眼确认两端和方向，再允许 `job.reviewedDiagonals` 记录实际确认过的 `B2` 或 `B3`。不能用它掩盖缺箭尖。

图像编辑时用原有单格和角色原始参考作为输入，只改变用户涉及的部分。留透明背景并逐格看轮廓，避免整个图集重画导致其余状态漂移。完整映射见 [图稿规格](production.md#逐张出图)。

## 单格修订与校准

项目结构示例（画风 12）

```text
project/
  job.json
  input/12/
    master.png
    F.png
    A.png
    B.png
    fix/A2.png    # I-beam
    fix/A5.png    # Hand
  run-*/qa/12/
    A2.png
    A5.png
    marker.png
    data.json
```

更新热点时，先查看 384 像素单格校准图。格内局部像素坐标 `(x,y)` 除以 3 得到配置的 128 单位坐标。程序会将其换算到 32、48、64、96 像素各档。Mac 取 48 点热点。圆角手指可找 alpha 较高的左上斜向边缘，工字中心可查中央行的实际竖杆左右边界再取平均。重建看红点必须实际落到尖端、指尖或功能中心，避免手指图标转向后仍使用旧坐标。

```json
{
  "themeName": "我的角色",
  "composition": "pointer-first",
  "hotspots": {
    "12": {
      "IBeam": [42.8, 63.5],
      "Hand": [4.3, 18.5]
    }
  }
}
```

这些坐标仅用于说明字段形状，必须按每个新图实际测量。通过 `kit.cjs mac` 重建后，`--changed` 可检查指定的角色名称：

```sh
python3 "$skill/scripts/mac_theme.py" verify "$cape" --preview "$page" \
  --previous "$old_cape" --changed IBeam
```

IBeam 有 3 个 Mac 别名，Hand 有 2 个。其余角色的实际图像、帧数、速度和热点应逐项相等。纯名称修订使用 `--previous "$old_cape"` 而不传 `--changed`。无需重新生成或改变未指定的角色。验收脚本读取文件结构与各别名，不执行网页代码。

<a id="apply-live"></a>

## Mac 实机应用

仅在用户明确要求应用或修改当前主题时执行。本技能附带导出器，其职责是制作 .cape。系统级应用由单独的 Mousecape SwiftUI 执行。可先核对现有版本和安装路径。缺失时可以按用户授权从 [官方发行页面](https://github.com/sdmj76/Mousecape-swiftUI/releases/latest) 下载、检查发布记录及签名并安装。已实测的版本为 1.3.1，当前版本以机器为准。

1. 核对现有主题列表，保存待替换的 .cape 或导出副本。常见应用路径 `/Applications/Mousecape.app`，本机主题存储目录 `~/Library/Application Support/Mousecape/capes`。读取当前应用的标识，可用 Swift Foundation 避免把 `defaults` 的 Unicode 转义误当作真实标识。

   ```sh
   swift -e 'import Foundation; print(UserDefaults(suiteName:"com.sdmj76.Mousecape")?.string(forKey:"MCAppliedCursor") ?? "")'
   ```

2. 确认新 .cape 已通过文件验证。用 `open -a /Applications/Mousecape.app "$cape"` 或通过应用界面导入。读回应用主题目录，按实际 `CapeName`、`Identifier` 和内容确认对应文件。导入器可重新编码 PNG 或为重名副本追加名称/标识，因此使用导入后的真实文件，不臆测路径。
3. 选中目标主题从界面应用。支持 CLI 的版本，也可将以下调用用于真实导入文件（以该版本 `mousecloak --help` 为准）。

   ```sh
   mousecloak="/Applications/Mousecape.app/Contents/MacOS/mousecloak"
   "$mousecloak" apply "$installed_cape"
   "$mousecloak" dump "$work/live.cape"
   python3 "$skill/scripts/mac_theme.py" verify "$cape" --preview "$page" --live "$work/live.cape"
   ```

   `work` 是本次工作目录。检查日志的注册统计、当前标识以及实际系统读回的热点、帧数和速率。系统 dump 可能含多余原生标识或重编码的图像，验证器允许这些差异并检查目标映射的几何/动画元数据。需要确认视觉时，将 dump 对应角色的 PNG 暂存，查看其真实方向、风格与透明背景。仅根据应用日志或图片预览不能断言所有系统角色已验证。

4. 更新已有主题可能出现 `主题名 (1)`。先确保新版已应用且旧文件有经核对的副本，再只删除用户要求替换的旧条目。用编辑 → Cape信息 → 名称 → 完成 → 保存恢复用户指定名称。Mousecape 编辑名称后可能生成新 Identifier，重新查找安装文件和应用状态，再同步交付 .cape 的 Identifier（如需一致）。核对实际显示名和已应用状态，复查系统读回。用户只要求增加主题时保留旧主题。
5. 若用户要求恢复，可在 Mousecape 中选择原主题重新应用，或者通过 文件 → 恢复系统默认光标；核对应用状态。安装、开机启动、系统安全选项分别遵循用户本次授权。

最后更新交付文件、预览 PNG 与对应 .cape 的 ZIP，校验 ZIP 内容一致性，给出改动的实际系统效果图或套装预览。保留当前工程、原图以及修订单格，方便后续对话继续制作。
