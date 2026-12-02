import 'package:sqflite/sqflite.dart';

import '../config/app_constants.dart';

class Migration {
  final int version;
  final Future<void> Function(Database db) up;

  const Migration(this.version, this.up);
}

final List<Migration> migrations = List.unmodifiable([
  Migration(2, (db) async {
    await db.execute(
      'ALTER TABLE bills ADD COLUMN amount_cents INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute('''
      UPDATE bills SET amount_cents = CAST(ROUND(amount * 100) AS INTEGER)
    ''');
  }),
  Migration(3, (db) async {
    await _createBookTables(db);

    // SQLite cannot add a NOT NULL REFERENCES column with a non-NULL default
    // while foreign keys are enabled. Rebuild bills inside the upgrade transaction.
    await _createBillsV3(db, 'bills_v3');
    await db.execute('''
      INSERT INTO bills_v3 (
        id, type, amount, category, note, date, amount_cents,
        created_at, updated_at
      )
      SELECT id, type, amount, category, note, date, amount_cents, date, date
      FROM bills
    ''');
    await db.execute('DROP TABLE bills');
    await db.execute('ALTER TABLE bills_v3 RENAME TO bills');
    await _createBillIndexes(db);
  }),
]);

Future<void> createSchemaV3(Database db) async {
  await _createBookTables(db);
  await _createBillsV3(db, 'bills');
  await _createBillIndexes(db);
}

Future<void> _createBookTables(Database db) async {
  await db.execute('''
    CREATE TABLE books (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      icon TEXT NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
    )
  ''');
  await db.execute('''
    CREATE TABLE categories (
      id TEXT PRIMARY KEY NOT NULL,
      book_id TEXT NOT NULL REFERENCES books(id),
      type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
      name TEXT NOT NULL,
      emoji TEXT NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      UNIQUE (book_id, type, name)
    )
  ''');
  await db.execute('''
    CREATE TABLE budgets (
      id TEXT PRIMARY KEY NOT NULL,
      book_id TEXT NOT NULL REFERENCES books(id),
      month TEXT NOT NULL,
      amount_cents INTEGER NOT NULL CHECK (amount_cents >= 0),
      UNIQUE (book_id, month)
    )
  ''');

  final batch = db.batch();
  batch.insert('books', {
    'id': AppConstants.defaultBookId,
    'name': AppConstants.defaultBookName,
    'icon': AppConstants.defaultBookIcon,
    'sort_order': 0,
  });
  for (final type in ['expense', 'income']) {
    final categories = AppConstants.categoriesForType(type);
    for (final (index, category) in categories.indexed) {
      batch.insert('categories', {
        'id': '${AppConstants.defaultBookId}:$type:$index',
        'book_id': AppConstants.defaultBookId,
        'type': type,
        'name': category.name,
        'emoji': category.emoji,
        'sort_order': index,
      });
    }
  }
  await batch.commit(noResult: true);
}

Future<void> _createBillsV3(Database db, String table) => db.execute('''
  CREATE TABLE $table (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL,
    amount REAL NOT NULL,
    category TEXT NOT NULL,
    note TEXT DEFAULT '',
    date TEXT NOT NULL,
    amount_cents INTEGER NOT NULL DEFAULT 0,
    book_id TEXT NOT NULL DEFAULT '${AppConstants.defaultBookId}'
      REFERENCES books(id),
    is_private INTEGER NOT NULL DEFAULT 0 CHECK (is_private IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    counterparty TEXT
  )
''');

Future<void> _createBillIndexes(Database db) async {
  await db.execute('CREATE INDEX idx_bills_date ON bills(date)');
  await db.execute('CREATE INDEX idx_bills_type ON bills(type)');
  await db.execute('CREATE INDEX idx_bills_book_date ON bills(book_id, date)');
}
