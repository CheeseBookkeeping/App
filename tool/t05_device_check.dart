// Build this Flutter target only under the Android applicationId below.
// First launch requires clean verifier app data; force-stop and relaunch for
// the process-reopen check. Look for T05CHECK FINAL in the Flutter logs.
import 'dart:io';

import 'package:cheesebookkeeping/db/database_helper.dart';
import 'package:cheesebookkeeping/models/bill.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

const _package = 'com.cheesebook.t05verify';
const _bookId = 'default';
const _month = '2026-04';
const _categorySeeds = {
  'expense': [
    ('餐饮', '🍜'),
    ('购物', '🛒'),
    ('交通', '🚌'),
    ('娱乐', '🎮'),
    ('学习', '📚'),
    ('社交', '🎉'),
    ('数码', '💻'),
    ('日用', '🧴'),
    ('其他', '📌'),
  ],
  'income': [
    ('兼职', '💼'),
    ('生活费', '🏠'),
    ('奖学金', '🏆'),
    ('红包', '🧧'),
    ('报销', '📋'),
    ('其他', '📌'),
  ],
};

void _equal(Object? actual, Object? expected, String label) {
  if (actual != expected || (expected is int && actual is! int)) {
    throw StateError('$label: expected $expected, got $actual');
  }
}

void _report(String message) => debugPrintSynchronously('T05CHECK $message');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String result;
  try {
    if (!Platform.isAndroid || !DatabaseHelper.isSupported) {
      throw StateError('Expected real Android sqflite support');
    }
    final directory = await getDatabasesPath();
    if (!path.split(directory).contains(_package)) {
      throw StateError('Not the verifier database directory: $directory');
    }
    final dbPath = path.join(directory, 'cheese_book.db');
    final marker = File(path.join(directory, 't05-first-run-complete'));
    final helper = DatabaseHelper();
    _report('ISOLATED_PATH $dbPath');
    if (await marker.exists()) {
      _equal(await databaseExists(dbPath), true, 'database from first launch');
      await _verifyFinalState(helper, dbPath);
      await helper.close();
      result = 'PROCESS_REOPEN_PASS';
    } else {
      _equal(await databaseExists(dbPath), false, 'clean verifier app data');
      await _exercise(helper, dbPath);
      await marker.writeAsString('PASS', flush: true);
      result = 'FRESH_MIGRATIONS_CRUD_FK_PASS';
    }
  } catch (error, trace) {
    result = 'FAIL $error';
    _report('$result\n$trace');
  }
  _report('FINAL $result');
  runApp(
    MaterialApp(
      home: Scaffold(body: Center(child: Text(result))),
    ),
  );
}

Future<void> _verifySchemaAndSeeds(Database db, String dbPath) async {
  _equal(db.path, dbPath, 'database path');
  _equal(await db.getVersion(), 3, 'schema version');
  _equal(
    Sqflite.firstIntValue(await db.rawQuery('PRAGMA foreign_keys')),
    1,
    'foreign keys enabled on connection',
  );
  _equal(
    (await db.rawQuery('PRAGMA foreign_key_check')).length,
    0,
    'foreign key violations',
  );
  final indexes = await db.rawQuery('PRAGMA index_list(bills)');
  for (final name in [
    'idx_bills_date',
    'idx_bills_type',
    'idx_bills_book_date',
  ]) {
    _equal(indexes.any((index) => index['name'] == name), true, name);
  }
  final book = (await db.query('books')).single;
  _equal(book['id'], _bookId, 'default book ID');
  _equal(book['name'], '日常', 'default book name');
  _equal(book['sort_order'], 0, 'default book order');
  _equal((await db.query('budgets')).length, 0, 'budget count');
  final categories = await db.query('categories', orderBy: 'sort_order');
  _equal(categories.length, 15, 'category count');
  for (final entry in _categorySeeds.entries) {
    final rows = categories.where((row) => row['type'] == entry.key).toList();
    _equal(rows.length, entry.value.length, '${entry.key} category count');
    for (final (index, (name, emoji)) in entry.value.indexed) {
      final row = rows[index];
      final label = '${entry.key} category $index';
      _equal(row['name'], name, '$label name');
      _equal(row['emoji'], emoji, '$label emoji');
      _equal(row['sort_order'], index, '$label order');
      _equal(row['book_id'], _bookId, '$label book ID');
    }
  }
}

Future<void> _exercise(DatabaseHelper helper, String dbPath) async {
  final fresh = await helper.database;
  await _verifySchemaAndSeeds(fresh, dbPath);
  _equal(await helper.getBillCount(), 0, 'fresh bill count');
  await helper.close();
  _report('FRESH_V3_PASS books=1 categories=15 budgets=0 bills=0');

  // Keep the v2 migration as the final database for process-reopen checks.
  for (final version in [1, 2]) {
    await deleteDatabase(dbPath);
    final rows = await _createLegacyFixture(dbPath, version);
    final migrated = await helper.database;
    await _verifySchemaAndSeeds(migrated, dbPath);
    _equal(
      await helper.getBillCount(),
      rows.length,
      'v$version migrated count',
    );
    for (final (index, source) in rows.indexed) {
      final id = source['id'] as String;
      final row = await _billRow(migrated, id);
      for (final entry in source.entries) {
        _equal(row[entry.key], entry.value, '$id preserved ${entry.key}');
      }
      final cents = version == 1 ? [123, 10013][index] : source['amount_cents'];
      _equal(row['amount_cents'], cents, '$id stored cents');
      _equal(row['book_id'], _bookId, '$id assigned book');
      _equal(row['is_private'], 0, '$id privacy');
      _equal(row['counterparty'], null, '$id counterparty');
      _equal(row['created_at'], source['date'], '$id created_at backfill');
      _equal(row['updated_at'], source['date'], '$id updated_at backfill');
      final bill = (await helper.getBillById(id))!;
      _equal(bill.category, source['category'], '$id category in CRUD read');
      _equal(bill.amountCents, cents, '$id cents in CRUD read');
      _equal(bill.note, source['note'] ?? '', '$id note in CRUD read');
    }
    _report(
      'V${version}_TO_V3_PASS rows=${rows.length} preserved incl. unknown category text',
    );
    if (version == 1) await helper.close();
  }

  final db = await helper.database;
  await _exerciseCrud(helper, db);
  await _exerciseForeignKeys(db);
  await helper.close();
  final reopened = await helper.database;
  _equal(identical(db, reopened), false, 'reopened handle');
  await _verifyFinalState(helper, dbPath);
  await helper.close();
  _report('HANDLE_REOPEN_PASS exact seeds and edited data persisted');
}

Future<List<Map<String, Object?>>> _createLegacyFixture(
  String dbPath,
  int version,
) async {
  final db = await openDatabase(
    dbPath,
    version: version,
    onCreate: (db, _) async {
      await db.execute('''CREATE TABLE bills (
      id TEXT PRIMARY KEY, type TEXT NOT NULL, amount REAL NOT NULL,
      category TEXT NOT NULL, note TEXT DEFAULT '', date TEXT NOT NULL
      ${version == 2 ? ', amount_cents INTEGER NOT NULL DEFAULT 0' : ''}
    )''');
      await db.execute('CREATE INDEX idx_bills_date ON bills(date)');
      await db.execute('CREATE INDEX idx_bills_type ON bills(type)');
    },
  );
  try {
    _equal(await db.getVersion(), version, 'fixture schema version');
    final rows = <Map<String, Object?>>[
      {
        'id': 'v$version-expense',
        'type': 'expense',
        'amount': 1.234,
        'category': '历史自定义分类',
        'note': null,
        'date': '2026-04-01T08:09:10.000',
        if (version == 2) 'amount_cents': 777,
      },
      {
        'id': 'v$version-income',
        'type': 'income',
        'amount': 100.125,
        'category': '兼职',
        'note': 'legacy income',
        'date': '2026-04-02T12:30:00.000',
        if (version == 2) 'amount_cents': 10012,
      },
    ];
    for (final row in rows) {
      await db.insert('bills', row);
    }
    return rows;
  } finally {
    await db.close();
  }
}

Future<Map<String, Object?>> _billRow(Database db, String id) async =>
    (await db.query('bills', where: 'id = ?', whereArgs: [id])).single;

Bill _bill(String id, int cents, String note, int day) => Bill(
  id: id,
  type: 'expense',
  amountCents: cents,
  category: '餐饮',
  note: note,
  date: DateTime(2026, 4, day),
);

Future<void> _exerciseCrud(DatabaseHelper helper, Database db) async {
  await helper.insertBill(_bill('current', 1, 'before edit', 3));
  await helper.insertBill(_bill('delete-me', 200, 'temporary', 4));
  final original = await _billRow(db, 'current');
  _equal(
    (await helper.getBillById('current'))?.amountCents,
    1,
    'created cents',
  );
  _equal(original['book_id'], _bookId, 'current default book');
  _equal(original['is_private'], 0, 'current privacy');
  _equal(original['counterparty'], null, 'current counterparty');
  final created = DateTime.parse(original['created_at'] as String);
  final originalUpdate = DateTime.parse(original['updated_at'] as String);
  _equal(created.isUtc && originalUpdate.isUtc, true, 'UTC insert timestamps');
  _equal(created, originalUpdate, 'insert timestamps agree');
  _equal(
    (await helper.getAllBills(limit: 2, offset: 1)).map((b) => b.id).join(','),
    'current,v2-income',
    'current CRUD pagination',
  );

  // Use a fixed previous timestamp so the assertion does not need a delay.
  const previousUpdate = '2000-01-01T00:00:00.000Z';
  await db.update(
    'bills',
    {'updated_at': previousUpdate},
    where: 'id = ?',
    whereArgs: ['current'],
  );
  await helper.updateBill(_bill('current', 125, 'after edit', 5));
  final edited = await _billRow(db, 'current');
  _equal(
    edited['created_at'],
    original['created_at'],
    'edit retains created_at',
  );
  final updated = DateTime.parse(edited['updated_at'] as String);
  _equal(
    updated.isUtc && updated.isAfter(DateTime.parse(previousUpdate)),
    true,
    'edit advances updated_at',
  );
  await helper.deleteBill('delete-me');
  _equal(await helper.getBillById('delete-me'), null, 'deleted current bill');
  _report('CRUD_PASS create/read/edit/delete and pagination');
}

Future<void> _expectForeignKeyError(
  Future<int> Function() operation,
  String label,
) async {
  try {
    await operation();
  } on DatabaseException catch (error) {
    if (!error.toString().contains('FOREIGN KEY constraint failed')) rethrow;
    return;
  }
  throw StateError('$label did not raise a foreign key error');
}

Future<void> _exerciseForeignKeys(Database db) async {
  await _expectForeignKeyError(
    () => db.update(
      'bills',
      {'book_id': 'missing'},
      where: 'id = ?',
      whereArgs: ['current'],
    ),
    'bill accepts orphan book',
  );
  await _expectForeignKeyError(
    () => db.insert('categories', {
      'id': 'orphan-category',
      'book_id': 'missing',
      'type': 'expense',
      'name': 'orphan',
      'emoji': '',
    }),
    'category accepts orphan book',
  );
  await _expectForeignKeyError(
    () => db.insert('budgets', {
      'id': 'orphan-budget',
      'book_id': 'missing',
      'month': _month,
      'amount_cents': 100,
    }),
    'budget accepts orphan book',
  );
  await _expectForeignKeyError(
    () => db.delete('books', where: 'id = ?', whereArgs: [_bookId]),
    'referenced book deletion',
  );
  _equal(
    (await _billRow(db, 'current'))['book_id'],
    _bookId,
    'failed update rolled back',
  );
  _report(
    'FK_PASS rejects orphan bills/categories/budgets and parent deletion',
  );
}

Future<void> _verifyFinalState(DatabaseHelper helper, String dbPath) async {
  await _verifySchemaAndSeeds(await helper.database, dbPath);
  _equal(await helper.getBillCount(), 3, 'persisted bill count');
  final bills = await helper.getBillsByMonth(_month);
  _equal(
    bills.map((b) => b.id).join(','),
    'current,v2-income,v2-expense',
    'bill date order',
  );
  _equal(bills.first.amountCents, 125, 'updated cents');
  _equal(bills.first.note, 'after edit', 'updated note');
  _equal(bills.first.date, DateTime(2026, 4, 5), 'updated date');
  _equal(bills.last.category, '历史自定义分类', 'unknown category on reopen');
  final summary = await helper.getMonthSummary(_month);
  _equal(summary['income'], 10012, 'monthly income cents');
  _equal(summary['expense'], 902, 'monthly expense cents');
  final groups = await helper.getCategoryStats(_month);
  _equal(groups.length, 2, 'expense stats group count');
  _equal(groups.first['category'], '历史自定义分类', 'top expense group');
  _equal(groups.first['total_cents'], 777, 'legacy category cents');
}
