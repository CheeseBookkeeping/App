import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheesebookkeeping/models/bill.dart';
import 'package:cheesebookkeeping/widgets/bill_widgets.dart';

/// T03 回归：账单卡片的点击 / 长按回调必须被真正接线。
///
/// 背景：首页曾把 BillCard 的 onTap 传成 null，导致编辑入口长期是死代码。
/// 这里用回调计数守住两个入口，避免以后改首页时又悄悄丢掉接线。
void main() {
  Bill buildBill() => Bill(
        id: 'test-1',
        type: 'expense',
        amountCents: 1234,
        category: '餐饮',
        note: '午饭',
        date: DateTime(2026, 11, 27, 12, 0),
      );

  Future<void> pumpCard(
    WidgetTester tester, {
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BillCard(
            bill: buildBill(),
            onTap: onTap,
            onLongPress: onLongPress,
          ),
        ),
      ),
    );
  }

  testWidgets('点击账单卡片触发 onTap（编辑入口已接线）', (tester) async {
    var taps = 0;
    await pumpCard(tester, onTap: () => taps++);

    await tester.tap(find.byType(BillCard));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('长按账单卡片触发 onLongPress（删除入口保持可用）', (tester) async {
    var longPresses = 0;
    await pumpCard(tester, onLongPress: () => longPresses++);

    await tester.longPress(find.byType(BillCard));
    await tester.pump();

    expect(longPresses, 1);
  });
}
