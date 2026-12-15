import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _dbFileName = 'el_galad.db';
const _keyStorageKey = 'el_galad_db_key';

const _secureStorage = FlutterSecureStorage(
  // أندرويد: AES-GCM مع مفتاح في الـKeystore (السلوك الافتراضي في v11).
  aOptions: AndroidOptions(),
  // iOS: المفتاح ما يطلعش من الجهاز ولا يروح في نسخة احتياطية.
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

/// مفتاح التشفير بيتولّد مرة واحدة على الجهاز ويتخزن في Keychain/Keystore.
/// مش بيطلع من الجهاز أبدًا، ومفيش نسخة منه في أي مكان تاني.
Future<String> _databaseKey() async {
  final existing = await _secureStorage.read(key: _keyStorageKey);
  if (existing != null && existing.isNotEmpty) return existing;

  final rng = Random.secure();
  final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
  final key = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  await _secureStorage.write(key: _keyStorageKey, value: key);
  return key;
}

/// الاتصال الحقيقي على الموبايل: قاعدة بيانات مشفّرة بـSQLCipher
/// (متظبّطة في pubspec.yaml تحت hooks.user_defines).
/// الملف ما ينفعش يتقرا أو يتعدل من بره التطبيق.
LazyDatabase openEncryptedDatabase() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, _dbFileName));
    final key = await _databaseKey();

    return NativeDatabase(
      file,
      setup: (db) {
        // لازم تتنفّذ قبل أي حاجة تانية على الاتصال.
        db.execute("PRAGMA key = '$key';");

        // Dart ممكن يقع على SQLite العادي بتاع النظام لو تحميل المكتبة فشل،
        // والقاعدة ساعتها هتبقى من غير تشفير. الفحص ده بيمنع ده يعدّي بالسكوت.
        final cipher = db.select('PRAGMA cipher_version;');
        if (cipher.isEmpty || '${cipher.first.values.first}'.isEmpty) {
          throw StateError(
            'SQLCipher مش متحمّل — القاعدة مش هتتشفّر، فالتطبيق مش هيفتحها.',
          );
        }
        db.execute('PRAGMA foreign_keys = ON;');
      },
    );
  });
}
