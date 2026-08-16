# 旅账 Travelog

一次旅行，一本独立的账。纯本地、免登录的旅行记账 App（Flutter · Android/iOS）。

> 极速记账（金额 → 分类 → 保存），支持 AA 分摊、多币种自动汇率、旅行报告长图与 CSV 导出。

## 功能

- **极速记账**：全屏自定义数字键盘，支持连加（`+`），一键保存
- **AA 分摊**：我独付 / 均摊 N 人 / 自定义分摊，自动计算"我的份额"
- **多币种**：内置全球 155 种币种（可搜国家名，如"新西兰"→ 新西兰元），汇率自动联网获取（三层缓存，静默刷新）
- **两级分类**：8 个预设一级分类 + 23 个子分类，图标（内置 Twemoji 图标库）与颜色均可自定义
- **统计页**：亮点总结卡、分类占比（点击下钻到小类别/备注）、每日趋势
- **旅行报告**：一键导出长图分享；账目 CSV 导出（Excel 可直接打开）
- **首页按月分组**：iOS 备忘录式「2026年8月」自动分组，按最后修改时间排序，无需输入时间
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
flutter test          # 88 个测试
flutter build apk --release
```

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
