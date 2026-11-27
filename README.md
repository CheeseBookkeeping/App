# 🧀 起司记账 (CheeseBookkeeping)

面向大学生群体的轻量化、治愈系离线记账应用。

## ✨ 特性

- **纯本地离线** — 基于 SQLite 本地存储，无需网络即可使用
- **治愈系 UI** — 暖黄起司风格、大圆角、柔和配色，告别红色焦虑式提醒
- **深色/浅色模式** — 自动适配系统主题
- **收支管理** — 快速记账，分类清晰，支持备注
- **月度统计** — 收支总览、分类排行，消费一目了然

## 🛠 技术栈

| 层级 | 技术 |
|------|------|
| 框架 | Flutter 3.41+ |
| 语言 | Dart 3.11+ |
| 本地存储 | SQLite (sqflite) |
| 状态管理 | StatefulWidget + ValueNotifier |
| 主题 | Material 3 (Material You) |

## 📁 目录结构

```
.
├── lib/
│   ├── main.dart              # 程序入口、主题挂载、底部导航
│   ├── pages/                 # 业务页面
│   │   ├── home_page.dart     # 「明细」：月度总览 + 按日分组
│   │   ├── add_bill_page.dart # 「记一笔」：类型、分类、金额、备注
│   │   ├── stats_page.dart    # 「统计」：分类排行
│   │   └── mine_page.dart     # 「我的」：数据概览与预留入口
│   ├── widgets/
│   │   └── bill_widgets.dart  # 账单卡片、统计卡片、分类网格、空状态
│   ├── db/
│   │   └── database_helper.dart  # SQLite 单例、建表、CRUD、统计查询
│   ├── models/
│   │   └── bill.dart          # 账单实体与 toMap/fromMap
│   ├── config/
│   │   ├── app_theme.dart     # 深浅色主题与配色
│   │   └── app_constants.dart # 收支分类定义
│   └── utils/
│       └── formatter.dart     # 金额 / 日期格式化
├── test/
│   └── widget_test.dart
├── docs/
│   ├── README.md                  # 文档地图（先读这个）
│   ├── 起司记账 · 需求基线.md          # 需求与红线（唯一事实源）
│   ├── 起司记账 · 开发任务点清单.md     # 任务点与进度（唯一事实源）
│   ├── 起司记账 · 新对话交接提示词（通用版）.md
│   ├── img/                       # 图标设计稿、报错截图
│   └── archive/                   # 早期需求原文
├── android/                   # Android 平台工程
└── ios/                       # iOS 平台工程
```

## 🚀 快速开始

### 环境要求

- Flutter SDK >= 3.41
- Android SDK（由 `android/local.properties` 指定）
- Android 真机 或 MuMu 模拟器

### 运行

```bash
flutter pub get
flutter run
```

### 构建

```bash
# 通用包
flutter build apk --release

# 按 CPU 架构拆分，单包体积约减半
flutter build apk --release --split-per-abi
```

## 📱 平台支持

| 平台 | 状态 |
|---|---|
| Android 真机 / 模拟器 | ✅ 支持（主目标） |
| iOS | ⚠️ 未验证 |
| Windows / Linux / macOS / Web | ❌ 不支持 |

`sqflite` 在桌面端与 Web 无可用实现，且 Web 无法编译 `dart:io`。非移动平台会渲染兜底提示页，不会卡在加载态。如需恢复某个桌面平台，在工程根执行 `flutter create --platforms=windows .` 即可重建，不会覆盖 `lib/`。

## 📋 开发路线图

- [x] 首页：收支总览 + 近期记录
- [x] 记账页：收入/支出选择、分类、金额录入
- [x] 统计分析：分类排行、收支占比
- [ ] 多账本管理
- [ ] 预算管理
- [ ] 私密账户 / 隐藏账目
- [ ] 借入借出、人情往来
- [ ] 周期扣费、存钱目标
- [ ] 校园 / 社会模式主题切换
- [ ] 云端同步 (PostgreSQL)

详细进度与待办见 [docs/README.md](docs/README.md)（文档地图）。

## 📄 开源协议

本项目采用 [MIT License](LICENSE)。

---

Made with 🧀 for college students.
