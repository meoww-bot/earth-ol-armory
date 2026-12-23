# 地球 Online · 装备库（Earth OL Armory）

把衣柜变成 RPG 装备库：像打游戏配装一样管理你的每一件衣服、追踪耐久度与回本进度（CPW），结合实时天气与 HSV 色彩和谐度算法，一键生成今日最佳出装方案。

## ✨ 核心功能

- **RPG 装备属性体系**：每件衣物拥有槽位、稀有度（普通 / 精良 / 稀有 / 史诗 / 传说）、六维战斗属性雷达图、绿字特殊词条、温区与热阻（CLO）。
- **三种录入方式**：
  1. **拍照 / 相册手动录入**：调用系统相机或相册，自动采样衣物中心区域主色调，支持关键词一键估算属性。
  2. **名称资料搜索**：内置 30+ 户外与日常经典单品百科（Arc'teryx 始祖鸟 Beta LT / Beta AR / Atom / Gamma / Cerium、Patagonia、Salomon XT-6 GTX、The North Face、Descente、Uniqlo、MUJI、COS、Gramicci、Levi's、New Balance 等），搜中英文名或货号一键导入。
  3. **官网链接导入**：支持抓取并解析 JSON-LD（`schema.org/Product`）、OpenGraph、价格、官方图、颜色与面料（若官网启用反爬/纯前端动态渲染，会自动降级提示并支持直接粘贴网页文字智能提取）。
- **耐久度与养护系统**：按材质与穿着场景/天气动态计算单次磨损（如雨天穿皮革损耗加倍、Cordura 耐磨减伤）；支持穿戴记账、清洗保养、补喷防水、修补、换季收纳与退役时间线。
- **购入时间 / 价格 / 回本统计**：多币种价格记录、折合人民币资产汇总、单次穿着成本（CPW）与目标回本进度条。
- **实时天气定位**：基于 `CoreLocation` + `CLGeocoder` 与免 Key 的 **Open-Meteo** 实时天气 API，支持 GPS 一键刷新与全球城市搜索切换；无权限或离线时优雅回退至演示天气。
- **智能出装工坊**：
  - 结合体感温度、风寒、降雨概率、昼夜温差与场景产热偏移，按三层穿衣法（CLO 热阻叠加）自动决定激活哪些槽位。
  - 基于 HSV 色轮与 60-30-10 中性锚定原则分析配色（如「山系大地色」「黑白灰极简」「单点提亮」「互补色平衡」），避开高饱和撞色冲突。
  - 支持锁定单件核心装备、手动替换单个槽位（实时预览配色分）、重抽搭配、收藏套装与一键穿戴结算耐久。

## 🎮 装备属性设计总览

| 模块 | 字段 / 指标 | 作用 |
| --- | --- | --- |
| 基础档案 | 名称、品牌、型号/货号、槽位（头/贴身/中层/外壳/下装/鞋履/包袋/配件）、稀有度、状态、尺码、重量、存放位置 | RPG 背包筛选、排序与展示 |
| 外观色彩 | 主色（Hex + 名称 + 色系家族） | 驱动 HSV 配色和谐度评分与色带预览 |
| 六维属性 (0–100) | **保暖 / 防水 / 防风 / 透气 / 机动 / 百搭** | 雷达图展示、战力计算与智能出装打分 |
| 绿字词条 (Perks) | 全压胶接缝、腋下透气拉链、速干排汗、抑菌防臭、便携自收纳、防晒 UPF50+、DWR 拒水涂层、Cordura 耐磨、GORE-TEX 薄膜、850FP 鹅绒、Vibram 强抓地等 | 修正磨损速率、清洗周期与环境评分 |
| 温区与热阻 | 舒适下限/上限（°C）、叠穿极限下限、估算热阻 CLO、防水等级 | 三层叠穿温区合成计算 |
| 耐久与养护 | 当前耐久 (0–100%)、累计穿着、距上次清洗、建议清洗周期、材质衰减系数、养护建议、日志时间线 | 磨损模拟、待洗/受损告警、寿命预估 |
| 经济与 ROI | 购入日期、渠道、原价/实付价、币种、维护费、单次成本 CPW、回本进度 | 统计总值与回本 MVP 榜单 |

## 🗂 项目结构

```text
earth-ol-armory/
├── EarthOLArmory.xcodeproj/        # Xcode 15/16 项目文件（已关联本地 ArmoryCore 包）
├── EarthOLArmory/                  # iOS 17+ SwiftUI 应用层
│   ├── EarthOLArmoryApp.swift
│   ├── Info.plist                  # 相机、相册、定位权限说明
│   ├── Assets.xcassets/
│   ├── Theme/RPGTheme.swift        # 暗黑战术金 RPG 主题与稀有度色系
│   ├── Platform/                   # ViewModel、GPS、图片存储、主色提取、相机封装
│   └── Views/                      # 总览、装备库、三合一录入、智能出装、统计、共享组件
└── Packages/ArmoryCore/            # 跨平台纯 Swift 核心引擎与单元测试
    ├── Package.swift
    ├── Sources/ArmoryCore/
    │   ├── Models/                 # 枚举、六维属性、色彩、装备、天气、套装模型
    │   ├── Engines/                # 耐久引擎、配色引擎、智能推断、出装推荐引擎
    │   ├── Services/               # 装备百科、官网 URL 解析、Open-Meteo 天气、JSON 存储、示例数据
    │   └── Utilities/
    └── Tests/ArmoryCoreTests/      # 完整 XCTest 单元测试
```

## 🚀 如何运行

### 1. 运行 iOS App（需要 Xcode 15.4 / 16+）

1. 双击打开 `EarthOLArmory.xcodeproj`。
2. 在 **Signing & Capabilities** 中选择你自己的 Apple Developer Team（真机调试需要；模拟器可直接运行）。
3. 选择 iOS 17.0+ 模拟器或真机，按 `Cmd + R` 运行。
   > 注：模拟器无物理摄像头，拍照录入会自动提示改用「从相册选择」。

### 2. 使用 GitHub Actions 云端打包（Intel Mac / 无新版 Xcode 适用）

推送到 `master` / `main` 或在 GitHub Actions 页面手动触发 `iOS Build & Test` 工作流（[ios-build.yml](.github/workflows/ios-build.yml)）：

- **`Test ArmoryCore`**：在 `macos-latest` 上运行 `swift test`，执行全部 `ArmoryCore` 单元测试。
- **`Build Unsigned iOS IPA`**：使用 `xcodebuild` 编译 `Release` / `iphoneos` 版本，打包生成未签名 `EarthOLArmory-unsigned.ipa` 并上传为 Artifact（保留 14 天）。
- 下载后可通过 Sideloadly / AltStore / SideStore / TrollStore 等工具签名或侧载安装到 iPhone。

### 3. 运行核心引擎单元测试（无需 Xcode，仅 Swift 工具链）

```bash
swift test --package-path Packages/ArmoryCore
```

## 📄 开源协议

本项目基于 [PolyForm Noncommercial License 1.0.0](LICENSE) 发布（仅限非商业用途）。
