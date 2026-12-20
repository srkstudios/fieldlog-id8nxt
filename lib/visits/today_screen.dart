import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme.dart';
import 'log_screen.dart';
import 'visit.dart';
import 'visit_controller.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  Future<void> _log(BuildContext context) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LogScreen()),
    );
    if (context.mounted && saved == true) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Visit saved on this phone'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(visitsProvider);
    final refresh = ref.read(visitsProvider.notifier).refresh;
    final log = state.log;
    return Scaffold(
      bottomNavigationBar: ActionBar(
        child: FilledButton.icon(
          onPressed: () => _log(context),
          icon: const Icon(Icons.add_rounded, size: 24),
          label: const Text('Log visit'),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: RefreshIndicator(
              onRefresh: refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    sliver: SliverToBoxAdapter(child: _Header(state, refresh)),
                  ),
                  if (log == null && state.error == null)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (log != null && log.today.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: _Empty(),
                    )
                  else if (log != null)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                      sliver: SliverList.separated(
                        itemCount: log.today.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, index) => _VisitCard(log.today[index]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.state, this.refresh);
  final VisitState state;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    final log = state.log;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pine,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.where_to_vote_rounded,
                color: lime,
                size: 25,
              ),
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Fieldlog',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  letterSpacing: -0.7,
                ),
              ),
            ),
            if (state.connected != null)
              _Badge(pending: !state.connected!, connection: true),
          ],
        ),
        const SizedBox(height: 32),
        const Text(
          'Today’s visits',
          style: TextStyle(
            fontSize: 33,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
          style: const TextStyle(color: muted, fontSize: 16),
        ),
        const SizedBox(height: 20),
        if (log != null) _Summary(state, refresh),
        if (state.error != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
            decoration: BoxDecoration(
              color: sand,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    state.error!,
                    style: const TextStyle(color: amber),
                  ),
                ),
                TextButton(onPressed: refresh, child: const Text('Retry')),
              ],
            ),
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.state, this.refresh);
  final VisitState state;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    final log = state.log!;
    final last = log.lastSync;
    final date = last == null || DateUtils.isSameDay(last, DateTime.now())
        ? ''
        : '${MaterialLocalizations.of(context).formatShortDate(last)} ';
    final subtitle = switch (state.connected) {
      true when state.syncing => 'Syncing visits…',
      _ when last != null =>
        'Last sync  $date${TimeOfDay.fromDateTime(last).format(context)}',
      false => 'Will sync when connected',
      null => 'Network status unknown',
      true when log.pending > 0 => 'Waiting to sync',
      true => 'Ready to sync',
    };
    final count = log.today.length;
    final todayPending = log.today
        .where((visit) => visit.syncedAt == null)
        .length;
    final earlierPending = log.pending - todayPending;
    return Container(
      decoration: BoxDecoration(
        color: pine,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      child: Row(
        children: [
          Icon(
            state.connected == false
                ? Icons.cloud_off_outlined
                : log.pending > 0
                ? Icons.cloud_upload_outlined
                : Icons.cloud_done_outlined,
            color: lime,
            size: 30,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count ${count == 1 ? "visit" : "visits"}  ·  $todayPending pending',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (earlierPending > 0)
                  Text(
                    '$earlierPending pending from earlier days',
                    style: const TextStyle(color: Colors.white),
                  ),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: mint)),
              ],
            ),
          ),
          if (state.syncing)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(color: lime, strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh and sync',
              onPressed: refresh,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white12,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.sync_rounded),
            ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard(this.visit);
  final Visit visit;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.schedule_rounded, color: muted, size: 17),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                TimeOfDay.fromDateTime(visit.createdAt).format(context),
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            _Badge(pending: visit.syncedAt == null),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          visit.shop,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          visit.outcome,
          style: const TextStyle(
            color: pine,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (visit.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            visit.note,
            style: const TextStyle(color: muted, fontSize: 15, height: 1.4),
          ),
        ],
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.pending, this.connection = false});
  final bool pending, connection;

  @override
  Widget build(BuildContext context) {
    final color = pending ? amber : pine;
    return Container(
      decoration: BoxDecoration(
        color: pending ? sand : mint,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            connection
                ? (pending ? Icons.wifi_off_rounded : Icons.circle)
                : (pending
                      ? Icons.access_time_rounded
                      : Icons.check_circle_outline_rounded),
            size: connection && !pending ? 9 : 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            connection
                ? (pending ? 'Offline' : 'Online')
                : (pending ? 'Pending' : 'Synced'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 28, vertical: 36),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 174,
          height: 128,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircleAvatar(radius: 62, backgroundColor: mint),
              Positioned(
                bottom: 14,
                child: Icon(Icons.storefront_rounded, size: 92, color: pine),
              ),
              Positioned(
                right: 20,
                top: 3,
                child: CircleAvatar(
                  radius: 21,
                  backgroundColor: lime,
                  child: Icon(Icons.place_rounded, color: pine, size: 28),
                ),
              ),
              Positioned(
                left: 16,
                top: 26,
                child: Icon(Icons.auto_awesome, size: 22, color: pine),
              ),
            ],
          ),
        ),
        SizedBox(height: 22),
        Text(
          'No visits yet',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'Log your first shop visit today.\nYou can save visits even when offline.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 16, height: 1.45),
        ),
      ],
    ),
  );
}
