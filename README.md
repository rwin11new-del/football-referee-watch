# ⚽ 足球裁判计时统计(Apple Watch 版)

运行在 Apple Watch 上的足球裁判辅助应用:比赛计时、进球统计(队伍 + 球员号码 + 时间)、红黄牌记录。
界面遵循苹果设计语言:圆角卡片、液态玻璃材质(watchOS 26 原生 `glassBackgroundEffect`,旧版本自动回退到半透明材质)。
**系统要求:watchOS 26.0+**(你的手表是 27.3,满足)。

## 功能

- **比赛计时**:上半场 / 中场 / 下半场 / 全场结束,支持 15/20/30/45 分钟半场,点击时钟暂停/继续,到点自动切换阶段
- **进球记录**:选择队伍、输入球员号码(可留空),自动记录比赛分钟数,比分实时累计
- **红黄牌记录**:同上,按队伍和号码记录
- **事件统计**:按时间倒序列出全部事件(进球/黄牌/红牌),支持撤销上一条
- **赛前设置**:自定义主客队名称

## 项目结构

```
FootballReferee/
├── project.yml                  # XcodeGen 工程描述(CI 上自动生成 .xcodeproj)
├── Info.plist                   # 由 XcodeGen 生成
├── Assets.xcassets/
└── Sources/
    ├── FootballRefereeApp.swift # App 入口
    ├── Models/
    │   ├── MatchModel.swift     # 队伍/阶段/事件类型定义
    │   └── MatchState.swift     # 计时与统计核心状态机
    └── Views/
        ├── ContentView.swift    # 赛前设置
        ├── MatchView.swift      # 比赛主界面(计时+比分+录入)
        ├── EventInputSheet.swift# 事件录入表单
        ├── EventsView.swift     # 事件统计列表
        └── GlassCard.swift      # 液态玻璃卡片/按钮组件
```

## 如何编译安装(无 Mac 方案)

watchOS 应用必须用 Xcode 编译,本项目通过 **GitHub Actions 免费 macOS 编译机**完成,
再在 Windows 上用 **Sideloadly / AltStore + 免费 Apple ID** 签名安装到手表。

### 第 1 步:推送到 GitHub 公开仓库

```bash
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin master
```

> 仓库需为 **Public**,否则 macOS 编译额度受限。

### 第 2 步:触发编译

推送后 `.github/workflows/build-watchos.yml` 自动运行(也可在 Actions 页手动触发)。
完成后在 Run 页面下载 **FootballReferee-watchos** artifact(内含未签名 `FootballReferee.app`)。

### 第 3 步:Windows 上签名安装

1. 安装 [Sideloadly](https://sideloadly.io)(或 AltStore),准备一个 Apple ID;
2. 用数据线连接 iPhone(手表应用通过手机安装),打开 Sideloadly;
3. 把解包出的 `FootballReferee.app` 拖入,Sideloadly 会用你的 Apple ID 重签名;
4. 安装到 iPhone 后,打开 iPhone 上的 **Watch App → 通用**,手表会自动安装配套的 watchOS 应用;
5. 首次需在手表「设置 → 通用 → VPN与设备管理」中信任开发者。

> ⚠️ 免费 Apple ID 签名 **7 天过期**,到期后重新用 Sideloadly 签一次即可
> (AltStore 在同一 Wi-Fi 下可自动重签)。若已付费开发者账号($99/年)则签一年。

## 在 Mac 上编译(如有)

```bash
cd FootballReferee
brew install xcodegen
xcodegen generate
open FootballReferee.xcodeproj
```

选择你的手表设备直接 Run 即可。