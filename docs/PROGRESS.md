# 开发进度与待办

> 更新时间：2026-11-27
> 需求见 [PRD.md](./PRD.md)，项目简介见 [../README.md](../README.md)

## 一、功能进度

| # | 模块 | 状态 | 备注 |
|---|---|---|---|
| 1 | 首页明细 | ✅ | 月度总览 + 按日分组 + 长按删除 |
| 2 | 记账页 | ✅ | 系统键盘、底部保存、分类网格 |
| 3 | 统计页 | ✅ | 当月分类排行（文字进度条），无图表 |
| 4 | 我的页 | ✅ | 数据概览；三处入口均为「即将上线」占位 |
| 5 | 多账本 | ⬜ | 需 schema 支持 `book_id` |
| 6 | 预算管理 | ⬜ | 需新增 `budgets` 表 |
| 7 | 私密账户 | ⬜ | 需 `is_private` 字段 + 入口 |
| 8 | 借入借出 | ⬜ | 需 `counterparty` 字段或独立表 |
| 9 | 周期 / 存钱目标 | ⬜ | 需新增 `recurring_rules`、`goals` 表 |
| 10 | 云端同步 | ⬜ | 远期，需先抽 repository 层 |

代码规模：`lib/` 11 个文件、约 1911 行。`flutter analyze` 零问题。

## 二、待办问题清单

### P0 — 影响可用性，优先修

**P0-1 冒烟测试必然失败**

- 改什么：`test/widget_test.dart`
- 怎么改：测试运行在 Windows 宿主，`DatabaseHelper.isSupported` 为 false，应用走兜底页，标题是 `🧀 起司记账`，而断言查的是 `起司记账`。两种解法任选：
  - 轻量：`expect(find.textContaining('起司记账'), findsWidgets);`
  - 彻底：把 `isSupported` 改成可注入（构造参数或 `@visibleForTesting` 静态字段），测试里注入 true，直接验证首页渲染。
- 代价与影响：10 行以内，不影响业务代码。

**P0-2 记一笔后统计页 / 我的页不刷新**

- 改什么：`lib/main.dart`、`lib/pages/stats_page.dart`、`lib/pages/mine_page.dart`
- 怎么改：`IndexedStack` 保留子页 State，`StatsPage` / `MinePage` 只在 `initState` 加载一次，而 `refreshNotifier` 只传给了 `HomePage`。短期把 notifier 透传给两个页面并 `addListener`；中期抽 `BillChangeNotifier` 单例，三个页面统一订阅。
- 代价与影响：约 30 行；若走中期方案需改动三个页面的初始化逻辑。

**P0-3 编辑账单是死代码**

- 改什么：`lib/pages/home_page.dart`
- 怎么改：`AddBillPage` 已支持 `editBill` 入参、`DatabaseHelper` 也有 `updateBill` / `getBillById`，但首页 `BillCard` 的 `onTap` 传的是 `null`，点击无响应。补 `onTap: () => Navigator.push(...AddBillPage(editBill: bill))`，返回 true 时触发刷新；同时把长按删除改为弹窗确认 + SnackBar 撤销。
- 代价与影响：约 30 行，无 schema 变更。

### P1 — 工程健康度

**P1-1 金额用 REAL 存 double**

- 改什么：`lib/models/bill.dart`、`lib/db/database_helper.dart`
- 怎么改：金额改存整数分 `amount_cents INTEGER`，`Bill` 对外保留 double，存取处 ×100 / ÷100；DB 版本升到 2，`_onUpgrade` 写迁移：`UPDATE bills SET amount_cents = CAST(ROUND(amount * 100) AS INTEGER)`。注意浮点累加会污染月度统计（`0.1 + 0.2`），越早改成本越低。
- 代价与影响：需同步修改 6 处读写点，涉及一次 schema 迁移。

**P1-2 数据库没有迁移骨架**

- 改什么：`lib/db/database_helper.dart`（`_onUpgrade` 目前是空实现）
- 怎么改：建 `lib/db/migrations.dart`，用 `List<Migration>` 按 `version` 顺序执行；先把 v1→v2（金额改整数分）作为第一个迁移写进去。后续每加一张表都追加一条，避免线上数据丢失。
- 代价与影响：新增 1 个文件，1 小时量级。

**P1-3 schema 缺一半维度**

- 改什么：`lib/db/database_helper.dart` 的 `_onCreate`
- 怎么改：功能 5~9 全部要动表，当前只有一张 `bills`。建议一次性补齐空表骨架：`books`（账本）、`budgets`（预算）、`categories`（分类，替代 `app_constants.dart` 里的硬编码），并给 `bills` 加 `book_id`、`created_at`、`is_private`。空表不影响现有功能，但能避免后面反复迁移。
- 代价与影响：1~2 天；硬编码分类迁移到表里需要一次性数据初始化。

**P1-4 页面直接调用 DatabaseHelper**

- 改什么：新增 `lib/data/bill_repository.dart`，页面改为依赖它
- 怎么改：现在三个页面各自 `new DatabaseHelper()` 并重复写 `_loading / _error` 三件套（约 60 行 × 3）。抽 repository 后，页面只关心数据，后面接云端同步时只换实现；再抽一个 `AsyncStateMixin` 收掉重复的 loading/error 逻辑。
- 代价与影响：半天，纯重构，不改行为。

### P2 — 体验与品牌

**P2-1 品牌信息未落地**

- 改什么：`android/app/src/main/AndroidManifest.xml`、`android/app/build.gradle.kts`、`android/app/src/main/res/mipmap-*`
- 怎么改：`android:label` 仍是 `cheesebookkeeping`（桌面显示小写英文），`applicationId` 仍是 `com.example.*`（无法上架）。改为 `起司记账` / `com.cheesebook`。图标现在还是 Flutter 默认蓝，`docs/img/app-icon-1092.png` 尺寸正好，配 `flutter_launcher_icons` 生成全套 mipmap。
- 代价与影响：1 小时；改 `applicationId` 会导致已安装的旧包无法覆盖升级（需卸载重装）。

**P2-2 记账页不能选日期**

- 改什么：`lib/pages/add_bill_page.dart`
- 怎么改：`Bill.date` 字段已存在，但保存时写死 `DateTime.now()`，补记前几天的账做不到。加一行日期选择，`showDatePicker` 需要 `flutter_localizations` 并配置 `locale: Locale('zh')`（这是唯一需要新增的依赖）。
- 代价与影响：半天，新增 1 个依赖。

**P2-3 统计页信息量偏薄**

- 改什么：`lib/pages/stats_page.dart`
- 怎么改：当前只有当月支出分类的文字进度条，没有趋势、没有收入结构。建议先加「近 6 个月收支折线」和「收入分类占比」，用 `CustomPainter` 手绘或引入 `fl_chart`（需权衡依赖体积）。
- 代价与影响：1~2 天，取决于是否引入图表库。

**P2-4 文档与界面文案不一致**

- 改什么：`lib/main.dart`、`README.md`
- 怎么改：AppBar 标题是「起司记账 / 统计分析 / 我的」，底部导航是「明细 / 统计 / 我的」，两套叫法。统一为「明细 / 统计 / 我的」，AppBar 只在首页显示应用名。
- 代价与影响：2 行。

## 三、开发环境

| 项 | 值 |
|---|---|
| 项目根 | `E:\Project\Own Project\CheeseBookkeeping` |
| Flutter | 3.41.6 stable / Dart 3.11.4 |
| Flutter SDK | `E:\Flutter SDK\flutter` |
| Android SDK | `E:\AndroidSDK` |
| 运行目标 | MuMu 模拟器 / Android 真机 |
| 依赖 | `sqflite` `path` `intl` `cupertino_icons` |

## 四、体积基线（2026-11-27 清理后）

| 项 | 清理前 | 清理后 |
|---|---|---|
| 工程目录 | 1.3 GB | 2.2 MB（含 `.git` 0.7 MB、文档图片 1 MB） |
| 其中 `build/` | 843 MB | 0（`flutter clean`） |
| 其中 `.dart_tool/` | 120 MB | 0（`pub get` 按需重建） |
| 其中 `windows/flutter/ephemeral` | 304 MB | 0（平台已移除） |

APK 体积与仓库体积无关联。Flutter release APK 的下限约 12~18 MB（引擎 `libflutter.so` 占 6~8 MB），如需进一步压缩用 `flutter build apk --split-per-abi`，单 ABI 约 7~8 MB。
