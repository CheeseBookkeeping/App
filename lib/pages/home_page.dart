import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../db/database_helper.dart';
import '../models/bill.dart';
import '../state/bill_change_notifier.dart';
import '../utils/formatter.dart';
import '../widgets/bill_widgets.dart';
import 'add_bill_page.dart';

/// 首页「明细」—— 收支总览 + 当月统计 + 按日分组账单列表
///
/// 注意：FAB 和底部栏由父级 MainShell 统一管理，本页不再自行持有。

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  final DatabaseHelper _db = DatabaseHelper();

  int _monthIncome = 0;
  int _monthExpense = 0;
  List<Bill> _bills = [];
  bool _loading = true;
  String? _error;

  String get _monthKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    BillChangeNotifier.instance.addListener(_loadData);
  }

  @override
  void dispose() {
    BillChangeNotifier.instance.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final summary = await _db.getMonthSummary(_monthKey);
      final bills = await _db.getBillsByMonth(_monthKey);
      if (mounted) {
        setState(() {
          _monthIncome = summary['income'] ?? 0;
          _monthExpense = summary['expense'] ?? 0;
          _bills = bills;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  /// 点击账单 → 进入编辑页；保存成功返回 true 时通知三个页面刷新
  Future<void> _openEditor(Bill bill) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddBillPage(editBill: bill)),
    );
    if (saved == true && mounted) {
      BillChangeNotifier.instance.notifyChanged();
    }
  }

  List<_DayGroup> _groupByDate() {
    final map = <String, List<Bill>>{};
    for (final bill in _bills) {
      final key = Formatter.fullDate(bill.date);
      map.putIfAbsent(key, () => []).add(bill);
    }
    return map.entries.map((e) {
      final date = DateTime.parse(e.key);
      return _DayGroup(date: date, bills: e.value);
    }).toList();
  }

  Future<void> _confirmDelete(Bill bill) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除账单'),
        content: Text('确定要删除这笔 ${bill.category} 的账单吗？\n${Formatter.amount(bill.amountCents)}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('删除', style: TextStyle(color: AppTheme.expenseColor))),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await _db.deleteBill(bill.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：$e')));
      }
      return;
    }

    BillChangeNotifier.instance.notifyChanged();
    if (!mounted) return;

    // 删除后给 5 秒撤销窗口；连续删除时只保留最近一次，避免撤销条排队
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content:
              Text('已删除 ${bill.category} ${Formatter.amount(bill.amountCents)}'),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () => _undoDelete(bill),
          ),
        ),
      );
  }

  /// 撤销删除 —— id 与 date 原样插回，账单回到原来的日期分组
  Future<void> _undoDelete(Bill bill) async {
    try {
      await _db.insertBill(bill);
      BillChangeNotifier.instance.notifyChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('撤销失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = Formatter.monthLabel(DateTime.now());

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    if (_bills.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          children: [
            StatsCard(
                income: _monthIncome,
                expense: _monthExpense,
                monthLabel: monthLabel),
            const SizedBox(height: 80),
            const EmptyState(),
          ],
        ),
      );
    }

    final groups = _groupByDate();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 100),
        itemCount: groups.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return StatsCard(
                income: _monthIncome,
                expense: _monthExpense,
                monthLabel: monthLabel);
          }
          final group = groups[index - 1];
          return _DaySection(
            group: group,
            onTap: _openEditor,
            onDelete: _confirmDelete,
          );
        },
      ),
    );
  }
}

/// 按天分组
class _DaySection extends StatelessWidget {
  final _DayGroup group;
  final Future<void> Function(Bill) onTap;
  final Future<void> Function(Bill) onDelete;

  const _DaySection({
    required this.group,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final totalExpense = group.bills
        .where((b) => b.type == 'expense')
        .fold<int>(0, (sum, b) => sum + b.amountCents);
    final totalIncome = group.bills
        .where((b) => b.type == 'income')
        .fold<int>(0, (sum, b) => sum + b.amountCents);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Row(
            children: [
              Text(Formatter.relativeDate(group.date),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(width: 8),
              Text(Formatter.weekday(group.date),
                  style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.color
                          ?.withValues(alpha: 0.7))),
              const Spacer(),
              if (totalExpense > 0)
                Text('支出 ${Formatter.amount(totalExpense)}',
                    style: TextStyle(fontSize: 12, color: AppTheme.expenseColor)),
              if (totalIncome > 0) ...[
                if (totalExpense > 0) const SizedBox(width: 8),
                Text('收入 ${Formatter.amount(totalIncome)}',
                    style: TextStyle(fontSize: 12, color: AppTheme.incomeColor)),
              ],
            ],
          ),
        ),
        ...group.bills.map(
          (bill) => BillCard(
            bill: bill,
            onTap: () => onTap(bill),
            onLongPress: () => onDelete(bill),
          ),
        ),
      ],
    );
  }
}

class _DayGroup {
  final DateTime date;
  final List<Bill> bills;
  const _DayGroup({required this.date, required this.bills});
}
