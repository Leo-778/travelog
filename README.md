# 旅账 Travelog

一次旅行，一本独立的账。纯本地、免登录的旅行记账 App（Flutter · Android/iOS）。

> 极速记账（金额、分类、保存同屏），支持 AA 分摊、多币种自动汇率、旅行报告长图与 CSV 导出。

## 功能

- **极速记账**：旅行中心界面，单屏录入，自定义数字键盘全程使用整数分计算，支持连加（`+`）与一键保存
- **AA 分摊**：我独付 / 均摊 N 人 / 自定义分摊，自动计算"我的份额"
- **多币种**：内置全球 155 种币种（可搜国家名，如"新西兰"→ 新西兰元），汇率自动联网获取（三层缓存，静默刷新）
- **两级分类**：8 个预设一级分类 + 23 个子分类，图标（内置 Twemoji 图标库）与颜色均可自定义
- **花费分析**：与记录共用统计口径，点击分类进入可编辑记录，保留返回位置；每日花费趋势
- **旅行报告**：一键导出长图分享；账目 CSV 导出（Excel 可直接打开）
- **旅行中心**：启动恢复当前旅行，集合区分进行中与历史；历史旅行支持补记，浏览历史不会改变当前旅行
- **旅行资料**：名称、常用消费币种、结束/恢复；每个账本的统计本币保持独立
- **外观**：明亮照片封面、珊瑚红主操作、浅色/深色/跟随系统
- **纯本地存储**：SQLite，零后端、免登录，隐私数据不出手机

## 技术栈

- Flutter 3.38 / Dart 3.10，Material 3
- flutter_riverpod · go_router · sqflite（SQLite）· fl_chart · share_plus · http
- 金额一律以**最小货币单位（分）的整数**存储，杜绝浮点误差
- 分层架构：核心领域逻辑（`lib/core`）纯 Dart 可单测；仓储接口 + SQLite/内存双实现（`lib/data`）；UI 按 feature 组织（`lib/features`）

## 构建与运行

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

### 开发预览

`flutter run -d chrome -t tool/preview.dart` 使用内存演示数据；正式入口仍为 `lib/main.dart`，原生使用 SQLite。设计参考保存在 `prototype_v3/`。

静态预览：`flutter build web --release --no-web-resources-cdn -t tool/preview.dart` 后执行 `python tool/serve_preview.py --port 8768`，访问 `http://localhost:8768/`。预览服务器仅监听本机，正确设置 JS/Wasm 类型。

数据库由 v3 自动升级至 v4，仅为旅行增加常用消费币种；旧记录金额、统计本币不重算。结束状态沿用归档字段，新版允许在历史旅行中补记。

### 真机验收

本轮重点是视觉与手感，自动化测试只负责行为和布局回归。安装 debug 包后请在手机上检查：

- 单手握持时，金额、常用分类和保存键是否容易够到
- 连续快速点按数字、`00`、小数点、删除和 `+` 连加是否跟手
- 普通按键和保存键的触觉反馈是否自然
- AA 分摊、日期、备注以及外币自动汇率是否仍可顺畅完成
- 浅色/深色模式下的文字、边框、选中态是否清晰
- 窄屏（约 320px 宽）时无横向溢出，中部内容可以滚动且键盘固定可达
- 系统字体放大至 200% 时，核心信息仍可阅读和操作

## 目录结构

```
lib/
  app/          路由、主题、Provider 组装
  core/         纯 Dart 领域逻辑（金额、分摊、分组、统计、币种、CSV）
  data/         SQLite schema、仓储实现、汇率服务与缓存
  features/     trips（首页/创建）、ledger（记账/时间线/统计/报告）、settings
  shared/       通用组件（Twemoji 图标、图标选择器、币种选择器）
test/           core 单测、data 仓储测试、widget 冒烟测试
tools/          图标库下载脚本
prototype/      早期 HTML 交互原型
```

## 图标版权

图标库为 [Twemoji 14.0.2](https://github.com/twitter/twemoji)（CC-BY 4.0，Twitter, Inc. 和其他贡献者），位于 `assets/icons/`；可通过 `tools/fetch_icons.ps1` 重新下载。

默认旅行封面沿用已确认的 AI 生成素材，来源与提示词见 `assets/travel/PROVENANCE.md`。中文使用随包提供的 Noto Sans SC（SIL Open Font License，见 `assets/fonts/OFL.txt`）。
