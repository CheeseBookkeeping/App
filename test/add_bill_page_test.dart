import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheesebookkeeping/models/bill.dart';
import 'package:cheesebookkeeping/pages/add_bill_page.dart';

/// T03 回归：编辑模式必须预填原账单数据。
///
/// 只在 UI 层测试，不触碰数据库（sqflite 不支持 Windows 测试宿主）。
void main() {
  testWidgets('编辑模式预填标题 / 金额 / 备注 / 分类', (tester) async {
    final bill = Bill(
      id: 'edit-1',
      type: 'expense',
      amountCents: 1234,
      category: '餐饮',
      note: '午饭',
      date: DateTime(2026, 11, 26, 18, 30),
    );

    await tester.pumpWidget(MaterialApp(home: AddBillPage(editBill: bill)));
    await tester.pump();

    expect(find.text('编辑账单'), findsOneWidget);
    expect(find.text('记一笔'), findsNothing);

    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList(growable: false);
    expect(fields.length, 2);
    expect(fields[0].controller?.text, '12.34');
    expect(fields[1].controller?.text, '午饭');

    // 分类网格里出现预选分类（emoji 与名称之间的空格数不做硬编码）
    expect(find.textContaining('餐饮'), findsOneWidget);
  });

  testWidgets('超过两位小数时给出提示且不保存', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AddBillPage()));
    await tester.enterText(find.byType(TextField).first, '1.234');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('请输入有效金额（大于 0，最多两位小数）'), findsOneWidget);
    expect(find.text('记一笔'), findsOneWidget);
    expect(find.textContaining('保存失败'), findsNothing);
  });

  testWidgets('新增模式标题为记一笔且金额为空', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AddBillPage()));
    await tester.pump();

    expect(find.text('记一笔'), findsOneWidget);
    expect(find.text('编辑账单'), findsNothing);

    final amountField = tester.widget<TextField>(find.byType(TextField).first);
    expect(amountField.controller?.text, '');
  });
}
