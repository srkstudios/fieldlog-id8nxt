import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'visit.dart';
import 'visit_repository.dart';
import 'visit_store.dart';

final repositoryProvider = Provider((ref) {
  final store = VisitStore(databaseFactory);
  ref.onDispose(store.close);
  final network = ref.watch(connectionProvider);
  final endpoint = StubEndpoint(
    hasNetwork: () async => (await network.checkConnectivity()).any(
      (n) => n != ConnectivityResult.none,
    ),
  );
  return VisitRepository(store, endpoint.put);
});

final connectionProvider = Provider((ref) => Connectivity());

final visitsProvider = NotifierProvider<VisitController, VisitState>(
  VisitController.new,
);

typedef VisitState = ({
  VisitLog? log,
  bool? connected,
  bool syncing,
  String? error,
});

class VisitController extends Notifier<VisitState> {
  late VisitRepository _repo;
  late Connectivity _connection;
  VisitLog? _log;
  bool? _connected;
  bool _syncing = false;
  String? _error;
  Timer? _midnight;
  int _check = 0;

  VisitState get _snapshot =>
      (log: _log, connected: _connected, syncing: _syncing, error: _error);

  @override
  VisitState build() {
    _repo = ref.read(repositoryProvider);
    _connection = ref.read(connectionProvider);
    final changes = _connection.onConnectivityChanged.listen((networks) {
      _check++;
      _setConnection(networks);
    }, onError: (_) => _setConnection(null));
    final lifecycle = AppLifecycleListener(onResume: refresh);
    final retry = Timer.periodic(const Duration(seconds: 30), (_) {
      if ((_log?.pending ?? 0) > 0 && !_syncing) refresh();
    });
    ref.onDispose(() {
      changes.cancel();
      retry.cancel();
      lifecycle.dispose();
      _midnight?.cancel();
    });
    scheduleMicrotask(refresh);
    return _snapshot;
  }

  void _publish() {
    if (ref.mounted) state = _snapshot;
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    _midnight?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(nextDay.difference(now), refresh);
    final check = ++_check;
    await _read();
    if (!ref.mounted) return;
    if (check != _check) {
      await _sync();
      return;
    }
    try {
      final networks = await _connection.checkConnectivity().timeout(
        const Duration(seconds: 4),
      );
      if (check == _check) _setConnection(networks);
    } on Exception {
      if (check == _check) _setConnection(null);
    }
  }

  void _setConnection(List<ConnectivityResult>? networks) {
    if (!ref.mounted) return;
    _connected = networks?.any((n) => n != ConnectivityResult.none);
    _publish();
    unawaited(_sync());
  }

  Future<void> _read() async {
    try {
      _log = await _repo.read();
      _error = null;
    } on Exception {
      _error = 'Couldn’t read visits on this phone.';
    }
    _publish();
  }

  Future<void> save(Visit visit) async {
    await _repo.save(visit);
    // A refresh failure must never tell the form to insert a committed row again.
    await _read();
    unawaited(_sync());
  }

  Future<void> _sync() async {
    if (!ref.mounted ||
        _connected != true ||
        _syncing ||
        (_log?.pending ?? 0) == 0) {
      return;
    }
    _syncing = true;
    _error = null;
    _publish();
    try {
      await _repo.sync(onAcknowledged: _read);
    } on VisitUploadException {
      await _read();
      _error = 'Sync failed. Your visits are safe on this phone.';
    } on Exception {
      _error = 'Couldn’t update sync status.';
    } finally {
      _syncing = false;
      _publish();
    }
  }
}
