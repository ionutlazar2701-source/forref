import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../l10n/app_localizations.dart';
import 'watch_sync_coordinator.dart';

/// Status for the exact match, separate from the official timeline.
class RehearsalReceiptNotice extends StatefulWidget {
  const RehearsalReceiptNotice({required this.matchId, super.key});

  final String matchId;

  @override
  State<RehearsalReceiptNotice> createState() => _RehearsalReceiptNoticeState();
}

class _RehearsalReceiptNoticeState extends State<RehearsalReceiptNotice> {
  WatchSyncCoordinator? _sync;
  Future<bool>? _received;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sync = AppScope.of(context).sync;
    if (identical(sync, _sync)) return;
    _sync?.rehearsalReceipts.removeListener(_refresh);
    _sync = sync;
    sync.rehearsalReceipts.addListener(_refresh);
    _received = sync.hasReceivedRehearsal(widget.matchId);
  }

  @override
  void didUpdateWidget(RehearsalReceiptNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.matchId != widget.matchId) {
      _received = _sync?.hasReceivedRehearsal(widget.matchId);
    }
  }

  void _refresh() => setState(() {
        _received = _sync?.hasReceivedRehearsal(widget.matchId);
      });

  @override
  void dispose() {
    _sync?.rehearsalReceipts.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        // Never keep a prior match's notice while loading another match.
        key: ValueKey(widget.matchId),
        future: _received,
        builder: (context, result) => result.data == true
            ? ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title:
                    Text(AppLocalizations.of(context).watchRehearsalReceived),
                contentPadding: EdgeInsets.zero,
              )
            : const SizedBox.shrink(),
      );
}
