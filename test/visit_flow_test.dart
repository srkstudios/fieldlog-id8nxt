import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fieldlog/main.dart';
import 'package:fieldlog/visits/visit.dart';
import 'package:fieldlog/visits/visit_controller.dart';
import 'package:fieldlog/visits/visit_repository.dart';
import 'package:fieldlog/visits/visit_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class Network implements Connectivity {
  final changes = StreamController<List<ConnectivityResult>>.broadcast();
  ConnectivityResult current = ConnectivityResult.none;
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [current];

  void reconnect() {
    current = ConnectivityResult.wifi;
    changes.add([current]);
  }
}

class MemoryStore implements VisitStore {
  final rows = <Visit>[];
  bool full = false;
  @override
  Future<void> insert(Visit visit) async {
    if (full) throw Exception('disk full');
    rows.add(visit);
  }

  @override
  Future<List<Visit>> pending() async =>
      rows.where((row) => row.syncedAt == null).toList();
  @override
  Future<VisitLog> read(DateTime now) async => (
    today: rows.toList(),
    pending: (await pending()).length,
    lastSync: rows.lastOrNull?.syncedAt,
  );
  @override
  Future<void> acknowledge(String id) async {
    final index = rows.indexWhere((row) => row.id == id);
    rows[index] = Visit.fromRow({
      ...rows[index].toRow(),
      'synced': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late MemoryStore store;
  late Network network;

  setUp(() {
    store = MemoryStore();
    network = Network();
  });
  tearDown(() => network.changes.close());

  testWidgets('a dropped signal prevents the stub from acknowledging a visit', (
    tester,
  ) async {
    bool online = true;
    final stub = StubEndpoint(failNext: false, hasNetwork: () async => online);
    final upload = stub.put(Visit.create('Shop', 'Closed', ''));
    final result = expectLater(upload, throwsA(isA<VisitUploadException>()));
    online = false;
    await tester.pump(const Duration(seconds: 1));
    await result;
  });

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(
            VisitRepository(store, StubEndpoint(failNext: true).put),
          ),
          connectionProvider.overrideWithValue(network),
        ],
        child: const Fieldlog(),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
  }

  testWidgets('offline entry, validation and safe retry after a full disk', (
    tester,
  ) async {
    await start(tester);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('No visits yet'), findsOneWidget);
    await tester.tap(find.text('Log visit'));
    await tester.pumpAndSettle();
    Future<void> save() async {
      await tester.ensureVisible(find.text('Save visit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save visit'));
      await tester.pumpAndSettle();
    }

    await save();
    expect(find.text('Enter a shop name'), findsOneWidget);
    expect(find.text('Enter an outcome'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'City Market');
    await tester.enterText(fields.at(1), 'Order received');
    await tester.enterText(fields.at(2), 'Deliver tomorrow');
    store.full = true;
    await save();
    expect(find.textContaining('Couldn’t save'), findsOneWidget);
    expect(find.text('City Market'), findsOneWidget);
    store.full = false;
    await save();
    expect(store.rows, hasLength(1));
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Deliver tomorrow'), findsOneWidget);
  });

  testWidgets(
    'offline startup, auto sync on reconnect, failed stub and manual retry',
    (tester) async {
      await store.insert(Visit.create('Deli', 'Closed', ''));
      await start(tester);
      expect(find.text('Deli'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      network.reconnect();
      await tester.pump();
      await tester.pump();
      expect(find.text('Syncing visits…'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.textContaining('Sync failed'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Synced'), findsOneWidget);
      expect(find.textContaining('Last sync'), findsOneWidget);
      expect(store.rows, hasLength(1));
    },
  );
}
