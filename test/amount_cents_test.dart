import 'package:cheesebookkeeping/models/bill.dart';
import 'package:cheesebookkeeping/utils/formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses decimal yuan directly into exact cents', () {
    expect(Formatter.parseAmountCents(' 0.1 '), 10);
    expect(Formatter.parseAmountCents('0.10'), 10);
    expect(Formatter.parseAmountCents('.01'), 1);
    expect(Formatter.parseAmountCents('12.'), 1200);
    expect(Formatter.parseAmountCents('00012.34'), 1234);
    expect(Formatter.parseAmountCents('90071992547409.93'), 9007199254740993);
  });

  test(
    'rejects invalid, nonpositive, overprecise and out-of-range amounts',
    () {
      for (final text in [
        '',
        '.',
        '0',
        '0.00',
        '-1',
        '0.001',
        '1.230',
        '1e3',
        'NaN',
        'Infinity',
        '1,000',
        '1 2',
        '92233720368547758.08',
      ]) {
        expect(Formatter.parseAmountCents(text), isNull, reason: text);
      }
    },
  );

  test('formats cents exactly, including negative balances', () {
    final cents = List.filled(
      3,
      Formatter.parseAmountCents('0.10')!,
    ).fold<int>(0, (sum, amount) => sum + amount);
    expect(Formatter.amount(cents), '¥0.30');
    expect(Formatter.amount(-123456), '-¥1,234.56');
    expect(Formatter.amount(0), '¥0.00');
    expect(Formatter.amount(9007199254740993), '¥90,071,992,547,409.93');
    expect(Formatter.amountInput(1), '0.01');
    expect(Formatter.amountInput(123456), '1234.56');
  });

  test('Bill serializes integer cents and ignores the legacy REAL column', () {
    final row = <String, dynamic>{
      'id': 'bill-1',
      'type': 'expense',
      'amount_cents': 1234,
      'category': 'food',
      'note': 'lunch',
      'date': '2026-12-02T12:30:00.000',
    };
    final bill = Bill.fromMap({...row, 'amount': 999.99});
    expect(bill.amountCents, 1234);
    expect(bill.amount, 12.34);
    expect(bill.toMap(), row);
  });
}
