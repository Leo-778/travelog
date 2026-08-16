# 旅账 (Travelog)

一次旅行，一本独立的账。记的是账单总额，管的是"**我**到底花了多少"。

独立 Flutter App（Android / iOS 优先，Web 兜底）。**免登录 · 纯本地 · 零后端**，所有数据存本地 SQLite，导出备份兜底。

## 核心概念

- **三金额模型**：账单总额（原币种）/ 我的份额（本币）/ 分摊明细。统计与报告只认"我的份额"。
- **智能分摊**："晚饭 ¥400，4 人" → 自动记入我的账本 ¥100（余数归我，账永远平）。
- **多币种**：原币种记账 + 汇率折算，统计统一本币。

完整需求见 `../doc/PRD-旅行记账App.md`。

## 技术栈

- Flutter + Material 3
- sqflite（本地 SQLite，唯一存储）
- 金额一律以**最小货币单位（分）的整数**存储，杜绝浮点误差

> 选型注：曾评估 Isar，但其 generator 已停更、与 Dart 3.10 不兼容（isar/isar#1564），改用 sqflite。

## 目录结构

```
lib/
├── core/            # 领域模型 + 纯函数（金额折算/分摊/分组/统计）
├── data/db/         # SQLite schema v1 + 预设分类种子
└── main.dart
test/
├── core/            # 纯函数单测（含性质测试）
└── data/            # 数据库 schema 测试
```

## 开发

```bash
flutter pub get
flutter test        # 33 个测试
flutter run         # Android/iOS/Web
```

Windows 下单元测试使用系统自带 `winsqlite3.dll`（见 `pubspec.yaml` 的 `hooks.user_defines` 配置），无需下载额外二进制。

## 里程碑

- [x] M0 骨架与核心域：工程、SQLite schema、核心纯函数（TDD）
- [x] M1 全部功能：旅行管理、极速记账、三模式分摊、时间线（搜索/筛选）、多币种、统计、报告长图、归档、CSV 导出、分类管理（51 测试全绿 + release 构建通过）—— **可发布 MVP**
- [ ] M2 增强（可选）：OCR / 自动汇率 / 换汇
