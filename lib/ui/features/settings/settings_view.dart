import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/cloud_config.dart';

import '../../../data/services/export_service.dart';
import '../../../domain/models/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key, required this.controller});
  final AppController controller;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final TextEditingController _businessCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _bagWtCtrl;
  late final TextEditingController _bardanaCtrl;
  late final TextEditingController _dhaltaCtrl;
  late final TextEditingController _labourCtrl;
  late final TextEditingController _payDaysCtrl;
  late final TextEditingController _labourKgCtrl;
  late final TextEditingController _labourPctCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _businessCtrl = TextEditingController(text: s.businessName);
    _ownerCtrl = TextEditingController(text: s.ownerName);
    _phoneCtrl = TextEditingController(text: s.phone);
    _addressCtrl = TextEditingController(text: s.address);
    _bagWtCtrl = TextEditingController(text: s.defaultBagWeightKg.toStringAsFixed(0));
    _bardanaCtrl = TextEditingController();
    _dhaltaCtrl = TextEditingController();
    _labourCtrl = TextEditingController();
    _payDaysCtrl = TextEditingController();
    _labourKgCtrl = TextEditingController();
    _labourPctCtrl = TextEditingController();
    _fillWeighingDefaults(s);
  }

  static String _grams(double kg) => (kg * 1000).round().toString();

  void _fillWeighingDefaults(AppSettings s) {
    _bagWtCtrl.text = s.defaultBagWeightKg.toStringAsFixed(0);
    _bardanaCtrl.text = _grams(s.defaultBardanaKgPerBag);
    _dhaltaCtrl.text = _grams(s.defaultDhaltaKgPerBag);
    _labourCtrl.text = _grams(s.defaultLabourKgPerBag);
    _payDaysCtrl.text = s.defaultPaymentDays.toString();
    _labourKgCtrl.text = s.labourKgPerQuintal.toString();
    _labourPctCtrl.text = s.buyingLabourPercent.toString();
  }

  @override
  void dispose() {
    for (final c in [_businessCtrl, _ownerCtrl, _phoneCtrl, _addressCtrl, _bagWtCtrl, _bardanaCtrl, _dhaltaCtrl, _labourCtrl, _payDaysCtrl, _labourKgCtrl, _labourPctCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _gramsField(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label, suffixText: 'g', isDense: true),
      );

  Future<void> _saveProfile() async {
    final s = AppSettings(
      businessName: _businessCtrl.text.trim().isEmpty ? 'DHAN Paddy Trading Co.' : _businessCtrl.text.trim(),
      ownerName: _ownerCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      defaultBagWeightKg: AppFormat.parseDouble(_bagWtCtrl.text, fallback: 50.0).clamp(1.0, 200.0),
      defaultBardanaKgPerBag: AppFormat.parseDouble(_bardanaCtrl.text, fallback: 700).clamp(0.0, 10000.0) / 1000.0,
      defaultDhaltaKgPerBag: AppFormat.parseDouble(_dhaltaCtrl.text, fallback: 200).clamp(0.0, 10000.0) / 1000.0,
      defaultLabourKgPerBag: AppFormat.parseDouble(_labourCtrl.text, fallback: 300).clamp(0.0, 10000.0) / 1000.0,
      defaultPaymentDays: AppFormat.parseInt(_payDaysCtrl.text, fallback: 15).clamp(0, 365),
      labourKgPerQuintal: AppFormat.parseDouble(_labourKgCtrl.text, fallback: 1.5).clamp(0.0, 20.0),
      buyingLabourPercent: AppFormat.parseDouble(_labourPctCtrl.text, fallback: 1.5).clamp(0.0, 20.0),
    );
    await widget.controller.saveSettings(s);
    if (mounted) showAppSnackBar(context, 'Business profile & defaults saved.');
  }

  Future<void> _backupJson() async {
    setState(() => _busy = true);
    try {
      final data = await widget.controller.exportAllData();
      await ExportService.shareJsonBackup(data);
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Backup failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreJson() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Restore from Backup?',
      message: 'Restoring a backup will replace all current data on this phone with the backup file contents.',
      confirmLabel: 'Select File',
      destructive: true,
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      final payload = await ExportService.pickJsonBackup();
      if (payload == null) return;
      await widget.controller.restoreAllData(payload);
      final s = widget.controller.settings;
      _businessCtrl.text = s.businessName;
      _ownerCtrl.text = s.ownerName;
      _phoneCtrl.text = s.phone;
      _addressCtrl.text = s.address;
      _fillWeighingDefaults(s);
      if (mounted) showAppSnackBar(context, 'Backup restored successfully!');
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Restore failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportAllCsv() async {
    if (widget.controller.transactions.isEmpty) {
      showAppSnackBar(context, 'No buying/loading records to export.', isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ExportService.shareTransactionsCsv(
        transactions: widget.controller.transactions,
        partyNames: widget.controller.partyNames,
        varietyNames: widget.controller.varietyNames,
        filePrefix: 'dhan_all_records',
        subject: 'All Paddy Records CSV',
        text: 'Complete paddy records export from Dhan Manager.',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'CSV export failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Backup')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Business Profile (Used on PDF Slips)',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _businessCtrl,
                        decoration: const InputDecoration(labelText: 'Firm / Mandi Name'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ownerCtrl,
                              decoration: const InputDecoration(labelText: 'Owner Name'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(labelText: 'Phone'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _addressCtrl,
                        decoration: const InputDecoration(labelText: 'Mandi / Address'),
                      ),
                      const SizedBox(height: 14),
                      const Text('Weighing Defaults',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _bagWtCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Default Bag Weight',
                                suffixText: 'kg/bag',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _payDaysCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Pay Farmer Within',
                                suffixText: 'days',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text('Cut per bag on buying (grams)',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _gramsField(_dhaltaCtrl, 'Dhalta')),
                          const SizedBox(width: 8),
                          Expanded(child: _gramsField(_bardanaCtrl, 'Jute Bori')),
                          const SizedBox(width: 8),
                          Expanded(child: _gramsField(_labourCtrl, 'Labour')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _labourKgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Daily labour wage',
                          suffixText: 'kg paddy per quintal weighed',
                          helperText: 'Wage = quintals weighed × this × paddy price',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _labourPctCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Labour cut on farmer bill',
                          suffixText: '% of amount',
                          helperText: 'Deducted from every new buying bill (e.g. 1.5%)',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saveProfile,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Save Settings'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: ListTile(
                  leading: Icon(
                    CloudConfig.enabled ? Icons.cloud_done_outlined : Icons.computer_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    CloudConfig.enabled ? 'Data saved in Supabase cloud' : 'Data saved on this computer',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    CloudConfig.enabled
                        ? 'Signed in as ${(Supabase.instance.client.auth.currentUser?.email ?? '-').replaceAll('@gmail.com', '')}'
                        : 'data/dhan_data.json in the DHAN folder',
                  ),
                  trailing: CloudConfig.enabled
                      ? TextButton(
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Sign out?',
                              message: 'Your data stays safe in Supabase. Sign in again to open it.',
                              confirmLabel: 'Sign Out',
                            );
                            if (!ok) return;
                            await Supabase.instance.client.auth.signOut();
                            if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                          },
                          child: const Text('Sign Out'),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.backup_outlined, color: AppColors.primary),
                      title: const Text('Backup Data (JSON)', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Save or share complete offline database backup'),
                      trailing: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.chevron_right),
                      onTap: _busy ? null : _backupJson,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.restore_outlined, color: AppColors.loading),
                      title: const Text('Restore from Backup (JSON)', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Restore records from a previously saved backup file'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy ? null : _restoreJson,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.file_download_outlined, color: AppColors.amber),
                      title: const Text('Export All Records (CSV)', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Open in Excel / Google Sheets'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy ? null : _exportAllCsv,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.delete_forever_outlined, color: AppColors.negative),
                      title: const Text(
                        'Clear All Records',
                        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.negative),
                      ),
                      subtitle: const Text('Deletes all parties, buying, loading, payments & adjustments'),
                      onTap: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Clear ALL Data?',
                          message: 'This cannot be undone unless you created a JSON backup first. Default paddy varieties will be kept.',
                          confirmLabel: 'Clear Everything',
                          destructive: true,
                        );
                        if (ok && context.mounted) {
                          await widget.controller.clearAllData();
                          if (context.mounted) showAppSnackBar(context, 'All records cleared.');
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'Dhan Manager • Offline SQLite • Weight in kg & Bags (Bora)',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
