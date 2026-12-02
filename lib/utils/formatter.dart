import 'package:intl/intl.dart';

/// 通用格式化工具
///
/// - 金额格式化：固定 2 位小数，加 ¥ 前缀，支持负数
/// - 日期格式化：提供常用的展示格式

class Formatter {
  Formatter._();

  /// 金额格式化 → ¥1,234.56
  /// 保持 2 位小数，让数字对齐更好看
  static String amount(int cents) {
    final text = amountInput(cents);
    final parts = text.split('.');
    final sign = cents < 0 ? '-' : '';
    final whole = cents < 0 ? parts.first.substring(1) : parts.first;
    final grouped = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',',
    );
    return '$sign¥$grouped.${parts.last}';
  }

  /// Amount in yuan, without currency symbol or grouping, for editing.
  static String amountInput(int cents) {
    final text = cents.toString();
    final sign = cents < 0 ? '-' : '';
    final digits = (cents < 0 ? text.substring(1) : text).padLeft(3, '0');
    final split = digits.length - 2;
    return '$sign${digits.substring(0, split)}.${digits.substring(split)}';
  }

  static final _decimalAmount = RegExp(r'^(\d*)(?:\.(\d{0,2}))?$');

  /// Parse a positive decimal amount directly into cents, with no rounding.
  static int? parseAmountCents(String input) {
    final match = _decimalAmount.firstMatch(input.trim());
    if (match == null) return null;
    final whole = match[1]!;
    final fraction = (match[2] ?? '').padRight(2, '0');
    final cents = int.tryParse('$whole$fraction', radix: 10);
    return cents != null && cents > 0 ? cents : null;
  }

  /// 简短日期 → 04/15
  static String shortDate(DateTime date) {
    return DateFormat('MM/dd').format(date);
  }

  /// 完整日期 → 2025-04-15
  static String fullDate(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  /// 月份标签 → 2025年4月
  static String monthLabel(DateTime date) {
    return DateFormat('yyyy年M月').format(date);
  }

  /// 星期几 → 周一、周二...
  static String weekday(DateTime date) {
    return DateFormat('EEE').format(date);
  }

  /// 完整时间 → 04/15 14:30
  static String dateTime(DateTime date) {
    return DateFormat('MM/dd HH:mm').format(date);
  }

  /// 相对时间描述 → 今天 / 昨天 / 前天 / 日期
  static String relativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff == 2) return '前天';
    return shortDate(date);
  }
}
