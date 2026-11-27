import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheesebookkeeping/db/database_helper.dart';
import 'package:cheesebookkeeping/main.dart';

/// 冒烟测试
///
/// `flutter test` 运行在宿主平台（Windows），而应用只支持 Android / iOS / macOS，
/// 因此真实的平台判定恒为 false。为了能测到「正常分支」，这里通过
/// [DatabaseHelper.debugSupportedOverride] 注入平台结果，覆盖两种走法：
///
/// 1. 支持平台 → 进入主框架（底部三栏 + 记一笔入口）；
/// 2. 不支持平台 → 渲染兜底提示页，不得出现无限转圈。
///
/// 第 2 条是历史故障（数据库初始化阻塞导致主页一直转圈）的回归测试。
void main() {
  tearDown(() {
    // 每个用例结束后复位，避免污染后续测试
    DatabaseHelper.debugSupportedOverride = null;
  });

  testWidgets('支持的平台进入主框架：底部导航与记一笔入口就位', (tester) async {
    DatabaseHelper.debugSupportedOverride = true;

    await tester.pumpWidget(const CheeseBookApp());
    await tester.pump();

    // 主框架就位
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('明细'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);

    // 首页 FAB 入口
    expect(find.text('记一笔'), findsOneWidget);

    // 不应误落到兜底页
    expect(find.text('抱歉，当前平台不支持'), findsNothing);
  });

  testWidgets('不支持的平台渲染兜底页，不会卡在加载态', (tester) async {
    DatabaseHelper.debugSupportedOverride = false;

    await tester.pumpWidget(const CheeseBookApp());
    await tester.pump();

    expect(find.text('抱歉，当前平台不支持'), findsOneWidget);

    // 兜底页不应出现任何加载指示器，也不应有导航栏
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
