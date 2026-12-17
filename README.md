# ⚽ 足球裁判计时统计（iPhone 版）

足球裁判辅助应用：比赛计时、进球统计、红黄牌、换人记录、加时赛与点球大战、赛后重要事件总结。
界面遵循苹果设计语言：圆角卡片、玻璃质感材质（超薄膜 + 细描边）。
**系统要求：iOS 16.0+**

> **为什么不是 Apple Watch 应用**
> 侧载工具（AltStore / Sideloadly）**不签嵌套的 watch 应用** —— 嵌套的 provisioning
> profile、capabilities、签名都不会被处理，Watch App 因此不提供安装入口。
> 参见 altstoreio/AltStore 的 #1859、#684、#229（2020 年提出，至今 open）。
> 因此本应用改为 iPhone 独立运行。
> bundle id 仍沿用 `com.qwaoyin.FootballRefereeCompanion` 不改名：换名会消耗免费账号的
> App ID 名额，且手机上旧的伴侣壳会被当成另一个应用留下。显示名仍是「足球裁判」。

## 功能

### 计时

- **分段独立计时**：上半场 / 下半场 / 加时上 / 加时下 **各自从 0 起算**，不是全场累计
- 支持 15 / 20 / 30 / 45 分钟半场（赛前选择），加时赛固定 15 分钟半场
- 点击时钟暂停 / 继续；本段踢满自动切入下一阶段，休息时停表
- **下一阶段**：进入下一计时段时计时自动归零
- **上一阶段**：弹窗询问「计时是否归零？」—— 选 *归零* 从 0 开始，选 *续表* 接着该段
  上次中断的读数继续（用于误触「下一阶段」后纠正）
- **结束比赛**：直接吹全场结束，带确认弹窗
- **返回主页**：退回赛前设置页，**比分和事件保留**，不清空

### 记录

- **进球**：队伍 + 球员号码 + 时间，比分实时累计
- **红黄牌**：同上
- **换人**：记录「下场号 → 上场号」
- **加时赛 / 点球大战**：由裁判在场上自主决定是否进入，不必赛前确定
- **点球大战记分**：逐轮记录每队进 / 失，可撤销最后一脚
- **撤销**：回退上一条事件（进球会同步回滚比分）
- **取消事件**：事件统计里左滑任意一条，弹窗确认后删除 —— 误判的进球 / 红黄牌 /
  换人可以直接纠正，进球取消时比分同步扣回
- **球服颜色**：每队最多选 3 色（预置 12 色色板），比分板、赛后总结、
  赛事回顾里以条纹展示队色，比分数字也跟随队色（深色队色自动回退语义色）
- **事件统计**：按时间倒序列出全部事件；分段计时后每条都带所在阶段，
  避免上下半场各自的 12′ 无法区分

### 跑动与心率

- **GPS 跑动追踪**:开球后记录跑动距离与路线(仅「使用期间」定位 + location
  后台模式,息屏也记);比赛时钟停表即暂停记点
- **事件轨迹点**:进球 / 红黄牌 / 换人记录发生时的坐标,赛后路线图上打标记
- **赛后地图**:总结里显示跑动折线与事件标记
- **HealthKit**:每场把跑动距离写成健康库样本(进"步行+跑步距离"趋势);
  心率读数来自**配对的 Apple Watch** 写进健康库的样本 —— iPhone 单机没有
  心率传感器,没有 Watch 时心率不显示,其余功能不受影响。
  卡路里不写:没有体重 / MET 依据,不往健康库里塞估的数
- 所有定位 / 健康数据只存本机,不上传

### 赛后总结与赛事回顾

全场结束后可查看：

- **各阶段用时** —— 超出规定时长时按「规定 + 补时」记，例如 45 分钟的半场踢到
  46:20 记作 **45+1**；没超时则显示 mm:ss
- **进球**、**红黄牌**、**换人** 逐条罗列

每场结束（手动「结束比赛」或时间自然走完）都会**归档**到主页的「赛事回顾」：

- 列表显示比分、结束时间、阶段与两队球服条纹，左滑可删除不想要的记录
- 点任意一场回看完整总结（与赛后总结同一套界面）
- 归档存 UserDefaults；常规时间结束后又进加时再结束，会更新同一条记录

## 项目结构

```
FootballReferee/
├── project.yml                  # XcodeGen 工程定义（单 target:iOS 应用）
├── Assets.xcassets/
│   └── AppIcon.appiconset/      # 1024×1024,无 alpha 通道
└── Sources/
    ├── FootballRefereeApp.swift
    ├── Models/
    │   ├── MatchModel.swift     # TeamSide / MatchPhase / MatchPeriod / EventKind / MatchEvent /
    │   │                        # PenaltyKick / GeoPoint / MatchSummary 协议 / SavedMatch 归档快照
    │   └── MatchState.swift     # 计时状态机 + 事件 + 点球 + 赛后统计 + 赛事回顾持久化
    ├── Services/
    │   ├── LocationTracker.swift   # Core Location 距离/路线累积
    │   └── HealthKitService.swift  # 体能训练 session + 心率样本观察
    └── Views/
        ├── ContentView.swift         # 赛前设置 / 入口 / 赛事回顾入口
        ├── MatchView.swift           # 比赛主界面
        ├── EventInputSheet.swift     # 事件录入
        ├── EventsView.swift          # 事件统计列表（左滑取消）
        ├── ShootoutView.swift        # 点球大战记分
        ├── SummaryView.swift         # 总结内容 + 赛后总结弹层
        ├── HistoryView.swift         # 赛事回顾列表（左滑删除）
        ├── MatchReviewView.swift     # 单场归档回顾
        ├── KitViews.swift            # 球服色板 / 条纹 / 颜色选择器
        ├── RouteMap.swift            # 跑动路线地图(折线 + 事件标记)
        └── GlassCard.swift           # UIDesign 尺寸常量 + 玻璃卡片 + 胶囊按钮
```

## 安装（无 Mac）

### 推荐：AltStore Source 在线安装

CI 每次构建会自动：版本号递增（`1.0.<构建号>`）→ 把 ipa、`source.json`、图标发布到 GitHub Pages。

- Source 地址：`https://rwin11new-del.github.io/football-referee-watch/source.json`
- 用法：AltStore → Browse → 添加 Source → 安装「足球裁判」
- 更新：仓库有新提交 → CI 发布新版本 → AltStore 的 My Apps 提示「有更新」，点一下即升级
- 完整 AltStore 配置（Windows 端 AltServer、自动续签、跨网络 Remote AltServer、故障排查）：
  见本地 `E:\AltStore\README.md`

### 备选：Sideloadly 手动侧载

1. 从 Actions 对应 run 下载 artifact **FootballReferee-ipa**，
   或直接取 Pages 上的 `FootballReferee-Companion-<构建号>.ipa`；
2. Windows 上安装 [Sideloadly](https://sideloadly.io)，准备你的 Apple ID；
3. 数据线连接 iPhone，把 `.ipa` 拖入工具，签名并安装；
4. 免费 Apple ID 签名 **7 天过期**，到期重新签一次（AltStore 连同一 Wi-Fi 可自动刷新）。

> 侧载后若主屏幕图标仍是空白，先删掉旧 app 再装 —— iOS 会缓存图标。

## 在 Mac 上编译（如有）

```bash
cd FootballReferee
brew install xcodegen
xcodegen generate
open FootballReferee.xcodeproj
```

Target 为 `FootballRefereeCompanion`（iPhone 应用）。