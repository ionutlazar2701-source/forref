import 'dart:io';

import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../officiate/minimal_watch_association.dart';

enum MobileWatchStatus { unconfigured, limited, attention }

MobileWatchStatus mobileWatchStatus(AppScope scope) {
  final visual = scope.sync.visualPairing;
  if (visual != null) {
    if (visual.associationState == 'uncertain' ||
        visual.status == 'offline' ||
        visual.status == 'storage') {
      return MobileWatchStatus.attention;
    }
    return switch (visual.associationState) {
      'unpaired' || 'revoked' => MobileWatchStatus.unconfigured,
      _ => MobileWatchStatus.limited,
    };
  }
  final root = scope.storageRoot;
  final identity = scope.captureIdentity;
  if (root == null) return MobileWatchStatus.limited;
  if (identity == null) {
    try {
      return FileSystemEntity.typeSync(DeviceAssociationStore(root).file.path,
                  followLinks: false) ==
              FileSystemEntityType.notFound
          ? MobileWatchStatus.unconfigured
          : MobileWatchStatus.limited;
    } on FileSystemException {
      return MobileWatchStatus.attention;
    }
  }
  final association = DeviceAssociationStore(root)
      .read(phoneInstallationId: identity.originDeviceId);
  if (association.uncertain) return MobileWatchStatus.attention;
  return association.paired
      ? MobileWatchStatus.limited
      : MobileWatchStatus.unconfigured;
}

String mobileWatchLabel(AppLocalizations l, MobileWatchStatus status) =>
    switch (status) {
      MobileWatchStatus.unconfigured => l.homeNoWatch,
      MobileWatchStatus.limited => l.accountConnectionUnknown,
      MobileWatchStatus.attention => l.accountAttention,
    };
