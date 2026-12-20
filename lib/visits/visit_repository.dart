import 'dart:async';

import 'visit.dart';
import 'visit_store.dart';

typedef Upload = Future<void> Function(Visit visit);

/// Simulates a PUT keyed by the client-generated ID. No data leaves the device.
class StubEndpoint {
  StubEndpoint({
    this.failNext = const bool.fromEnvironment('FAIL_FIRST_SYNC'),
    this.hasNetwork,
  });
  bool failNext;
  final Future<bool> Function()? hasNetwork;
  final _accepted = <String>{};

  Future<void> put(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (await hasNetwork?.call() == false) throw const VisitUploadException();
    if (failNext) {
      failNext = false;
      throw const VisitUploadException();
    }
    _accepted.add(visit.id);
  }
}

class VisitUploadException implements Exception {
  const VisitUploadException();
}

class VisitRepository {
  VisitRepository(
    this.store,
    this.upload, {
    this.timeout = const Duration(seconds: 8),
  });
  final VisitStore store;
  final Upload upload;
  final Duration timeout;

  Future<VisitLog> read() => store.read(DateTime.now());
  Future<void> save(Visit visit) => store.insert(visit);

  Future<void>? _active;

  // Re-read after each batch to pick up visits saved mid-upload.
  Future<void> sync({Future<void> Function()? onAcknowledged}) =>
      _active ??= _drain(onAcknowledged).whenComplete(() => _active = null);

  Future<void> _drain(Future<void> Function()? onAcknowledged) async {
    while (true) {
      final visits = await store.pending();
      if (visits.isEmpty) return;
      for (final visit in visits) {
        try {
          await upload(visit).timeout(timeout);
        } on Exception {
          // Leave the row pending, including when the response was lost.
          throw const VisitUploadException();
        }
        await store.acknowledge(visit.id);
        await onAcknowledged?.call();
      }
    }
  }
}
