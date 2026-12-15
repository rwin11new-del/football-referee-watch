# ⚽ 足球裁判计时统计(Apple Watch 版)

运行在 Apple Watch 上的足球裁判辅助应用:比赛计时、进球统计(队伍 + 球员号码 + 时间)、红黄牌记录。
界面遵循苹果设计语言:圆角卡片、玻璃质感材质(超薄膜 + 细描边,watchOS 26+ 系统自动呈现液态玻璃观感)。
**系统要求:watchOS 26.0+**(兼容 watchOS 27.x)。

## 功能

- **比赛计时**:上半场 / 中场 / 下半场 / 全场结束,支持 15/20/30/45 分钟半场,点击时钟暂停/继续,到点自动切换阶段
- **进球记录**:选择队伍、输入球员号码(可留空),自动记录比赛分钟数,比分实时累计
- **红黄牌记录**:同上,按队伍和号码记录
- **事件统计**:按时间倒序列出全部事件(进球/黄牌/红牌),支持撤销上一条
- **赛前设置**:自定义主客队名称

## 项目结构

```
FootballReferee/
├── project.yml                  # XcodeGen:两个 target(watchOS 应用 + iOS 伴侣壳)
├── Assets.xcassets/
├── Sources/                     # watchOS 主应用源码
│   ├── FootballRefereeApp.swift
│   ├── Models/(MatchModel / MatchState)
│   └── Views/(ContentView / MatchView / EventInputSheet / EventsView / GlassCard)
└── Companion/                   # iOS 伴侣壳:仅指引页,用于携带 watch 应用侧载
    └── FootballRefereeCompanionApp.swift
```

## 如何编译安装(无 Mac:iOS 伴侣包侧载)

watchOS 独立应用无法从 Windows 直接安装。本项目用 **iOS 伴侣壳应用** 携带 watch 应用:
CI 产出 `FootballReferee-Companion.ipa`(内嵌 `FootballRefereeCompanion.app/Watch/FootballRefereeWatch.app`)。

### 第 1 步:下载编译产物

代码推送到 GitHub 公开仓库后 Actions 自动编译,在 Actions 页对应 run 下载 artifact **FootballReferee-ipa**:

- `FootballReferee-Companion.ipa` — 伴侣包(侧载用,主要产物)
- `FootballReferee-Watch-unsigned.zip` — 独立 watch 应用(有 Mac 时可用)

### 第 2 步:侧载到 iPhone

**推荐:AltStore Source 在线安装**(见下文「AltStore Source」一节);传统方式:

1. Windows 上安装 [Sideloadly](https://sideloadly.io) 或 AltStore,准备你的 Apple ID;
2. 数据线连接 iPhone,把 `.ipa` 拖入工具,用 Apple ID 签名并安装到手机;
3. 免费 Apple ID 签名 **7 天过期**,到期重新签一次(AltStore 连同一 Wi-Fi 可自动刷新)。

### 第 3 步:通过 Watch App 装到手表

1. 打开 iPhone 上的「Watch」App →「我的手表」;
2. 下滑到「可用应用」,找到「足球裁判」,点安装,手表会自动安装;
3. 若手表端提示无法安装(免费账号的 watch 描述文件存在不确定性),备选:
   - **借一台 Mac**:Xcode 打开工程,scheme 选 `FootballRefereeWatch`,直连安装到手表;
   - **云 Mac + 付费开发者账号 + TestFlight**(签名一年有效)。

## AltStore Source(在线更新,推荐)

CI 每次构建会自动:版本号递增(`1.0.<构建号>`)→ 把 ipa、`source.json`、图标发布到 GitHub Pages。
手机 AltStore 添加 Source 后即可在线安装/更新"足球裁判",签名续签由 AltStore/AltServer 自动接管:

- Source 地址:`https://rwin11new-del.github.io/football-referee-watch/source.json`
- 用法:AltStore → Browse → 添加 Source → 安装"足球裁判" → 再用 Watch App 装到手表
- 更新:仓库有新提交 → CI 发布新版本 → AltStore 的 My Apps 提示"有更新",点一下即升级
- 完整 AltStore 配置(Windows 端 AltServer、自动续签、跨网络 Remote AltServer、故障排查):见本地 `E:\AltStore\README.md`

## 在 Mac 上编译(如有)

```bash
cd FootballReferee
brew install xcodegen
xcodegen generate
open FootballReferee.xcodeproj
```

- Scheme `FootballRefereeWatch`:独立 watch 应用,直接 Run 到手表
- Scheme `FootballRefereeCompanion`:iOS 伴侣壳(侧载携带 watch 应用用)