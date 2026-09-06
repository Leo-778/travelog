---
name: "旅账 · 旅行中心交互样稿"
description: "打开当前旅行，记录与分析共用上下文，录入后回到来处。"
colors:
  accent: "#cd3040"
  accent-hover: "#c12e3b"
  accent-soft: "#fff0f1"
  surface: "#ffffff"
  bg: "#f7f8fa"
  ink: "#20252c"
  muted: "#626973"
  line: "#eceef1"
  soft: "#f2f4f6"
  success: "#287963"
  dark-accent: "#f87980"
  dark-accent-hover: "#ff9499"
  dark-accent-soft: "#392429"
  dark-surface: "#1c2026"
  dark-bg: "#15181d"
  dark-ink: "#f2f3f5"
  dark-muted: "#a9aeb8"
  dark-line: "#30353e"
  dark-soft: "#292e36"
  dark-success: "#85d7b6"
  dark-primary-text: "#25191b"
typography:
  body:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Microsoft YaHei", sans-serif'
    fontSize: "14px"
  collection-heading:
    fontSize: "27px"
    fontWeight: 750
    lineHeight: 1.3
    letterSpacing: "-0.8px"
  workspace-title:
    fontSize: "19px"
    fontWeight: 650
    lineHeight: 1.35
    letterSpacing: "-0.5px"
  entry-title:
    fontSize: "18px"
    fontWeight: 650
  label:
    fontSize: "12px"
  amount:
    fontSize: "48px"
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: "-1.5px"
  workspace-total:
    fontSize: "34px"
    fontWeight: 650
    lineHeight: 1.3
    letterSpacing: "-1px"
  collection-total:
    fontSize: "25px"
    fontWeight: 650
    letterSpacing: "-0.7px"
rounded:
  chip: "9px"
  input: "12px"
  icon-tile: "13px"
  save: "14px"
  button: "15px"
  record-action: "16px"
  workspace-photo: "17px"
  card: "22px"
  sheet-top: "27px"
  device: "34px"
spacing:
  compact: "8px"
  row-gap: "12px"
  collection-inset: "22px"
  workspace-inset: "23px"
  sheet-inset: "24px"
components:
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.surface}"
    rounded: "{rounded.button}"
    typography: "{typography.body}"
  button-primary-hover:
    backgroundColor: "{colors.accent-hover}"
  button-primary-dark:
    backgroundColor: "{colors.dark-accent}"
    textColor: "{colors.dark-primary-text}"
  record-action:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.surface}"
    rounded: "{rounded.record-action}"
    width: "100%"
  chip:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.muted}"
    rounded: "{rounded.chip}"
    padding: "0 9px"
    typography: "{typography.label}"
  chip-selected:
    backgroundColor: "{colors.accent-soft}"
    textColor: "{colors.accent}"
  field:
    backgroundColor: "{colors.bg}"
    textColor: "{colors.ink}"
    rounded: "{rounded.input}"
    padding: "11px 13px"
  collection-trip:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.card}"
  workspace-tab:
    textColor: "{colors.muted}"
    typography: "{typography.body}"
  workspace-tab-active:
    textColor: "{colors.ink}"
---

# Design System: 旅账 · 旅行中心交互样稿

## Overview

**Creative North Star: "打开旅行，就能记一笔"**

延续明亮照片、白色空间、墨色金额与珊瑚红操作。当前旅行默认打开记录；记录与分析是同一旅行的两个视图。本文依据 `prototype.fragment.html` 与 `app.js`，只描述浏览器内存样稿；独立评审为 ship，范围见 [REVIEW.md](REVIEW.md)。

## Colors

日夜语义色沿用 frontmatter。珊瑚红突出主要动作、选项和分析条形；灰色承担层级与分隔。样稿外层固定浅色，说明与字标固定日间前景色；App 日夜主题独立。照片日期用白字与底部渐变保持可读。

## Typography

全局使用系统无衬线字体；金额使用等宽数字。旅行标题 19px、集合标题 27px、录入标题 18px；正文 14px，辅助文字下限 12px。旅行总额 34px，集合总额 25px，录入金额基准 48px，长金额按可用宽度缩小并完整呈现。

## Layout

`tl-workspace-*` 依次组织旅行身份、112px 照片、金额口径、粘性记录／分析标签和滚动内容。`tl-record-dock` 固定在滚动区外，仅含本旅行的记账动作。

390px 手机显示单屏；桌面从 1120px 起并列旅行、集合、录入三屏，统一高 824px、宽 350px，1300px 起宽 370px。430px 以下宽度自适应，高度受视口约束。内容左右通常留 22–24px。

## Elevation & Depth

流水以一像素分隔；照片、柔灰底与留白建立层次。阴影用于桌面设备外壳、底部面板、提示及口径选中态。手机外壳去除阴影；精确值见 sidecar。

## Shapes

主按钮圆角 15px，记账按钮 16px、最小高 50px；照片 17px，集合卡 22px，面板顶部 27px。输入框 12px，选项 9px、最小高 40px。可见焦点为 3px 强调色描边。

## Components

`tl-collection-*` 只展示旅行选择、创建及应用偏好，无流水、无底栏。`tl-workspace-tabs` 用墨色文字与珊瑚下划线标记当前视图；分析分类可下钻当前旅行的筛选记录。

`tl-entry-context` 同时显示操作与旅行名。保存或取消恢复来源视图、旅行、筛选、口径与滚动位置；未改动直接关闭，有修改才确认放弃。历史旅行显示“补记一笔”。`trip-details` 仅含名称、常用币种与结束／恢复。

`activeTripId` 表示当前进行中的旅行；设备 `tripId` 表示浏览对象；`draft.tripId` 固定费用归属。浏览历史旅行不改变当前旅行，保存按草稿归属更新。

## Do's and Don'ts

- **Do** 保留明确旅行身份、完整金额、可见焦点及减少动态效果设置。
- **Do** 延续颜色与照片风格，让旅行动作和金额成为阅读重点。
- **Don't** 恢复旧底部三项导航，或把源码中未渲染的旧 CSS 当作现行规范。
- **Don't** 将演示费用、汇率和 AI 封面描述为真实数据或生产集成。
