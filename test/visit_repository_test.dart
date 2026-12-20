import 'dart:async';
import 'dart:io';

import 'package:fieldlog/visits/visit.dart';
import 'package:fieldlog/visits/visit_repository.dart';
import 'package:fieldlog/visits/visit_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late VisitStore store;
  late Directory temp;
  late Visit visit;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fieldlog-');
    store = VisitStore(databaseFactoryFfi, path: '${temp.path}/log.db');
    visit = Visit.create(' Corner Shop ', 'Order placed', 'Two boxes');
    await store.insert(visit);
  });
  tearDown(() async {
    await store.close();
    await temp.delete(recursive: true);
  });

  test(
    'a failed upload survives restart and retries with its original ID',
    () async {
      final ids = <String>[];
      final repo = VisitRepository(store, (row) async {
        ids.add(row.id);
        if (ids.length == 1) throw const SocketException('unreachable');
      });
      await expectLater(repo.sync(), throwsA(isA<VisitUploadException>()));
      await store.close();
      final log = await repo.read();
      expect(log.pending, 1);
      expect(log.lastSync, isNull);
      expect(log.today.single.toRow(), visit.toRow());
      expect(log.today.single.shop, 'Corner Shop');
      await repo.sync();
      await store.close();
      await repo.sync();
      expect(ids, [visit.id, visit.id]);
      final result = await repo.read();
      expect(result.pending, 0);
      expect(result.lastSync, isNotNull);
      expect(result.today.single.syncedAt, result.lastSync);
    },
  );

  test('a timeout leaves a visit pending', () async {
    final repo = VisitRepository(
      store,
      (_) => Completer<void>().future,
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(repo.sync(), throwsA(isA<VisitUploadException>()));
    expect((await store.pending()).single.id, visit.id);
  });

  test(
    'overlapping triggers share uploads and pick up a concurrent save',
    () async {
      final ids = <String>[];
      final started = Completer<void>();
      final finish = Completer<void>();
      final repo = VisitRepository(store, (row) async {
        ids.add(row.id);
        if (!started.isCompleted) started.complete();
        await finish.future;
      });
      final first = repo.sync();
      await started.future;
      final second = Visit.create('B', 'Closed', '');
      await repo.save(second);
      final again = repo.sync();
      finish.complete();
      await Future.wait([first, again]);
      expect(ids, [visit.id, second.id]);
      expect((await repo.read()).today.first.id, second.id);
    },
  );

  test('midnight filters the list but never discards pending work', () async {
    final now = visit.createdAt;
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final log = await store.read(tomorrow);
    expect(log.today, isEmpty);
    expect(log.pending, 1);
    await VisitRepository(store, (_) async {}).sync();
    expect((await store.read(tomorrow)).pending, 0);
  });
}
