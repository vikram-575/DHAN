import 'package:flutter/material.dart';

import '../../../domain/models/party.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';

/// Deletes a farmer or buyer who has no slips and no payments, after asking.
/// The repository checks again on the latest data, so a party that has just
/// got an entry from another device is kept. Returns true when deleted.
Future<bool> deletePartyWithConfirm(BuildContext context, AppController controller, Party party) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Delete ${party.name}?',
    message:
        '${party.village.isEmpty ? party.name : '${party.name}, ${party.village}'} '
        'has no slips or payments. This cannot be undone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!ok) return false;
  final deleted = await controller.deleteParty(party.id);
  if (context.mounted) {
    showAppSnackBar(
      context,
      deleted ? '${party.name} deleted.' : 'Not deleted: ${party.name} has slips or payments.',
      isError: !deleted,
    );
  }
  return deleted;
}
