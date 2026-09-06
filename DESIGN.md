---
name: "旅账 · Travelog"
description: "照片承载旅行记忆，记录与分析共用旅行上下文。"
colors:
  accent: "#CD3040"
  accent-strong: "#CD3040"
  accent-soft: "#FFF0F1"
  paper: "#FFFFFF"
  surface: "#FFFFFF"
  surface2: "#F2F4F6"
  ink: "#20252C"
  ink2: "#525A65"
  ink3: "#626973"
  line: "#ECEEF1"
  dark-accent: "#F87980"
  dark-accent-strong: "#F87980"
  dark-accent-soft: "#392429"
  dark-paper: "#15181D"
  dark-surface: "#1C2026"
  dark-surface2: "#292E36"
  dark-ink: "#F2F3F5"
  dark-ink2: "#D4D7DD"
  dark-ink3: "#A9AEB8"
  dark-line: "#30353E"
  dark-on-primary: "#25191B"
typography:
  display:
    fontFamily: "Travelog Sans"
    fontSize: "46px"
    fontWeight: 700
    letterSpacing: "-1.2px"
  headline:
    fontFamily: "Travelog Sans"
    fontSize: "34px"
    fontWeight: 700
    letterSpacing: "-0.8px"
  title:
    fontFamily: "Travelog Sans"
    fontSize: "22px"
    fontWeight: 700
  body:
    fontFamily: "Travelog Sans"
    fontSize: "14px"
    lineHeight: 1.45
  label:
    fontFamily: "Travelog Sans"
    fontSize: "15px"
    fontWeight: 700
rounded:
  control: "10px"
  tile: "14px"
  panel: "18px"
  dock: "24px"
  cover: "17px"
  chip: "999px"
spacing:
  xxs: "4px"
  xs: "8px"
  sm: "12px"
  md: "16px"
  lg: "20px"
  xl: "24px"
  xxl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.accent-strong}"
    textColor: "{colors.surface}"
    rounded: "{rounded.tile}"
  input:
    backgroundColor: "{colors.surface2}"
    textColor: "{colors.ink}"
    rounded: "{rounded.tile}"
    padding: "14px 16px"
  chapter-switcher:
    backgroundColor: "{colors.surface2}"
    textColor: "{colors.ink}"
    rounded: "{rounded.tile}"
    padding: "4px"
  chip:
    backgroundColor: "{colors.accent-soft}"
    textColor: "{colors.accent}"
    rounded: "{rounded.chip}"
  card:
    backgroundColor: "{colors.surface2}"
    rounded: "{rounded.panel}"
---

# Design System: 旅账

## Overview
**Creative North Star: "旅行中心"**

照片承载旅行记忆，珊瑚色突出关键操作，留白和清晰数字支撑旅行中的快速记录。已批准的 prototype_v3 提供方向；Flutter 实现是本文件的事实来源。

**Key Characteristics:**
- 旅行上下文贯穿记录、分析和临时录入。
- 照片、单珊瑚强调色与中性承载面。
- 自托管中文字体、等宽金额数字和浅深两套主题。

## Colors
Primary 使用珊瑚色标示主操作、选中与新增反馈；Neutral 使用白色或炭黑页面、层次表面、三级文字及细分隔线。前置 token 对应 lib/app/theme.dart 的 AppColors；dark 前缀表示深色对应值。
深色主按钮使用 dark-on-primary 文字。分类数据色保留用户色相，并通过 mutedCategory 与中性灰混合，避免抢占主操作的注意力；它们不是额外品牌强调色。

## Typography
显示与正文统一使用 Travelog Sans：pubspec.yaml 注册 assets/fonts/NotoSansSC-Variable.ttf，即自托管 Noto Sans SC 可变字体。主题显式按各角色字重设置 wght 轴；金额通过 tabularFigures 使用等宽数字。
前置尺寸以 px 表达 Flutter 逻辑像素。补充角色包括标题 28/16/14、正文 16/12、标签 13/12；它们以 theme.dart 为准，页面局部调整不自动成为全局规范。

## Layout
旅行集合 → 旅行工作空间 → 记录 / 分析；记一笔作为临时录入层，完成或取消回到打开它的上下文。分析分类可进入同一旅行的记录筛选。
集合与工作空间主要水平留白为 22，通用间距来自 TravelSpacing。操作最小触达尺寸来自 TravelTouch.minimum（48）；内容根据可用空间与键盘调整，不固化设备外框。
统计本币与常用录入币种独立：工作空间金额按旅行本币汇总，常用币种只影响下一笔录入，不能暗中改变既有账单的统计口径。

## Elevation & Depth
主题中的应用栏、卡片与浮动操作按钮使用零阴影，以表面明度、细线和间距表达层次。底部录入与对话框沿用 Material 容器语义。
TravelMotion 提供按压 120ms、控件 180ms、覆盖层 240ms；章节切换控件和键盘尊重系统减少动画设置。

## Shapes
control、tile、panel、dock 分别承载小控件、按钮 / 输入、面板与浮动操作的圆角。旅行封面局部使用 cover，筛选 chip 使用胶囊外形；不要把原型的设备圆角转成应用布局约束。

## Components
- 主按钮使用 accentStrong，浅色白字、深色深墨字；输入框采用 surface2，聚焦边框使用 accent（1.4）。
- ChapterSwitcher 让记录和分析等宽并列，以中性选中表面、文字字重和语义状态表达当前章节。
- TripCover 使用随包图集 assets/travel/travel-covers.webp；当前封面是装饰性 AI 图集，不代表用户真实拍摄地点。
- 记录按日组织；金额、统计范围和币种需要一同可读。录入层提供金额键盘、分类、币种 / 汇率及保存反馈。
- .impeccable/design.json 的 HTML/CSS 是面板预览译本；Flutter 控件与主题仍是交互和数值的实现依据。

## Do's and Don'ts
- Do 通过 AppColors 与 TravelSpacing / TravelRadii 复用主题和尺度。
- Do 保持旅行、章节、筛选与录入返回的上下文连续。
- Do 显示统计口径和币种，金额使用等宽数字。
- Don't 把常用录入币种当成旅行统计本币。
- Don't 把装饰封面标注为用户真实旅行照片。
- Don't 将浏览器预览、自动测试或 APK 构建通过写成原生设备验收通过。

本轮交接：117 项测试、analyze 和 APK 构建通过；docs/ui-redesign-review.md 的 ship 结论限代码提交。原生设备视觉与交互验收不在已确认范围内。
