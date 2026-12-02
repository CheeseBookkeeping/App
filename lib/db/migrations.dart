import 'package:sqflite/sqflite.dart';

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
]);
