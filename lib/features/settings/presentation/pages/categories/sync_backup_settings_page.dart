import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../app/di/injection_container.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../core/auth/app_lock_controller.dart';
import '../../../../../core/backup/backup_file_sharer.dart';
import '../../../../../core/backup/google_drive_backup_service.dart';
import '../../../../../core/errors/exception_mapper.dart';
import '../../../../../core/errors/failures.dart';
import '../../../../../shared/components/action_feedback.dart';
import '../../../../../shared/components/app_page_container.dart';
import '../../../../auth/domain/entities/auth_entities.dart';
import '../../../domain/usecases/settings_usecases.dart';
import '../../bloc/settings_bloc.dart';
import '../../widgets/settings_confirmation.dart';
import '../../widgets/settings_feedback.dart';

class SyncBackupSettingsPage extends StatefulWidget {
  const SyncBackupSettingsPage({
    super.key,
    required this.session,
    required this.canWrite,
  });

  final AuthSession session;
  final bool canWrite;

  @override
  State<SyncBackupSettingsPage> createState() => _SyncBackupSettingsPageState();
}

class _SyncBackupSettingsPageState extends State<SyncBackupSettingsPage> {
  String? _driveEmail;
  bool _driveAutoBackup = false;
  bool _isDriveLoading = false;

  @override
  void initState() {
    super.initState();
    _loadDriveState();
  }

  Future<void> _loadDriveState() async {
    final drive = sl<GoogleDriveBackupService>();
    final email = await drive.connectedEmail();
    final auto = await drive.isAutoBackupEnabled();
    if (!mounted) return;
    setState(() {
      _driveEmail = email;
      _driveAutoBackup = auto;
    });
  }

  Future<String?> _askPassphrase(
    BuildContext context, {
    required String title,
    String confirmLabel = 'Confirmer',
  }) async {
    final controller = TextEditingController();
    String? error;

    final value = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Phrase secrète (min. 8 caractères)',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                final trimmed = controller.text.trim();
                if (trimmed.length < 8) {
                  setDialogState(() => error = 'Minimum 8 caractères requis.');
                  return;
                }
                Navigator.pop(ctx, trimmed);
              },
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return value;
  }

  Future<void> _exportBackup(BuildContext context, String shopName) async {
    final passphrase = await _askPassphrase(
      context,
      title: 'Sauvegarde chiffrée (.venteapp)',
      confirmLabel: 'Créer',
    );
    if (passphrase == null || !context.mounted) return;

    try {
      final file = await ActionFeedback.runWithBlockingLoader(
        context: context,
        message: 'Création de la sauvegarde chiffrée…',
        action: () => sl<CreateShopBackup>()(
          shopId: widget.session.shop.id,
          shopName: shopName,
          passphrase: passphrase,
        ),
      );
      if (file == null || !context.mounted) return;

      final isDesktop =
          !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
      if (isDesktop) {
        final savePath = await sl<AppLockController>().runWithLockSuppressed(
          () => FilePicker.platform.saveFile(
            dialogTitle: 'Exporter la sauvegarde locale',
            fileName: file.filename,
            type: FileType.custom,
            allowedExtensions: const ['venteapp'],
          ),
        );
        if (savePath == null || !context.mounted) return;
        final finalPath = savePath.toLowerCase().endsWith('.venteapp')
            ? savePath
            : '$savePath.venteapp';
        await File(finalPath).writeAsBytes(file.bytes, flush: true);
        if (!context.mounted) return;
        context.read<SettingsBloc>().add(const SettingsLoadRequested());
        await SettingsFeedback.showSuccess(
          context: context,
          title: 'Sauvegarde exportée',
          message: 'Fichier enregistré :\n$finalPath',
        );
      } else {
        await BackupFileSharer.share(file, subject: 'Sauvegarde $shopName');
        if (!context.mounted) return;
        context.read<SettingsBloc>().add(const SettingsLoadRequested());
        await SettingsFeedback.showSuccess(
          context: context,
          title: 'Sauvegarde créée',
          message: 'Le fichier .venteapp a été préparé pour export.',
        );
      }
    } on Failure catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Sauvegarde impossible',
        message: friendlyErrorMessage(e),
      );
    } catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Sauvegarde impossible',
        message: friendlyErrorMessage(e),
      );
    }
  }

  Future<void> _restoreBackup(BuildContext context) async {
    final confirmed = await SettingsFeedback.confirm(
      context: context,
      title: 'Restaurer une sauvegarde ?',
      message:
          'Les données actuelles de cette boutique seront remplacées. '
          'Cette action est irréversible.',
      confirmLabel: 'Continuer',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    final picked = await sl<AppLockController>().runWithLockSuppressed(
      () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['venteapp'],
        withData: true,
      ),
    );
    if (picked == null || picked.files.isEmpty || !context.mounted) return;

    var bytes = picked.files.first.bytes;
    final pickedPath = picked.files.first.path;
    if ((bytes == null || bytes.isEmpty) && pickedPath != null) {
      bytes = await File(pickedPath).readAsBytes();
    }
    if (!context.mounted) return;
    if (bytes == null || bytes.isEmpty) {
      SettingsFeedback.showErrorMessage(
        context,
        'Impossible de lire le fichier sélectionné.',
      );
      return;
    }

    final passphrase = await _askPassphrase(
      context,
      title: 'Phrase secrète de la sauvegarde',
      confirmLabel: 'Restaurer',
    );
    if (passphrase == null || !context.mounted) return;

    try {
      await ActionFeedback.runWithBlockingLoader(
        context: context,
        message: 'Restauration en cours…',
        action: () => sl<RestoreShopBackup>()(
          shopId: widget.session.shop.id,
          bytes: bytes!,
          passphrase: passphrase,
        ),
      );
      if (!context.mounted) return;
      context.read<SettingsBloc>().add(const SettingsLoadRequested());
      await SettingsFeedback.showSuccess(
        context: context,
        title: 'Restauration terminée',
        message: 'Les données de la boutique ont été restaurées.',
      );
    } on Failure catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Restauration impossible',
        message: friendlyErrorMessage(e),
      );
    } catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Restauration impossible',
        message: friendlyErrorMessage(e),
      );
    }
  }

  Future<void> _uploadToDrive(BuildContext context, String shopName) async {
    final passphrase = await _askPassphrase(
      context,
      title: 'Sauvegarde Google Drive',
      confirmLabel: 'Envoyer',
    );
    if (passphrase == null || !context.mounted) return;

    try {
      final file = await ActionFeedback.runWithBlockingLoader(
        context: context,
        message: 'Préparation de la sauvegarde…',
        action: () => sl<CreateShopBackup>()(
          shopId: widget.session.shop.id,
          shopName: shopName,
          passphrase: passphrase,
        ),
      );
      if (file == null || !context.mounted) return;

      final drive = sl<GoogleDriveBackupService>();
      final message = await ActionFeedback.runWithBlockingLoader(
        context: context,
        message: 'Upload vers Google Drive…',
        action: () => drive.uploadBackup(file),
      );
      if (!context.mounted) return;
      context.read<SettingsBloc>().add(const SettingsLoadRequested());
      await SettingsFeedback.showSuccess(
        context: context,
        title: 'Sauvegarde sur Drive',
        message: message ?? 'Fichier uploadé dans le dossier ARIKE.',
      );
    } on Failure catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Upload Drive impossible',
        message: friendlyErrorMessage(e),
      );
    } catch (e) {
      if (!context.mounted) return;
      await SettingsFeedback.showErrorDialog(
        context,
        title: 'Upload Drive impossible',
        message: friendlyErrorMessage(e),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Synchronisation & Sauvegarde'),
      ),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          final config = state.configuration;
          if (config == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final syncEnabled = config.sync.enabled;

          return AppPageContainer(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_sync_outlined, size: 32, color: theme.colorScheme.primary),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offline-First & Cloud',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Gestion de la synchronisation continue et des sauvegardes de la base de données locale.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Cloud Sync
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SettingsSwitchListTile(
                          title: const Text('Synchronisation cloud automatique'),
                          subtitle: const Text('Envoie et récupère les données dès qu\'une connexion est disponible'),
                          value: syncEnabled,
                          confirmationTitle: 'Synchronisation Cloud',
                          confirmationMessage: syncEnabled
                              ? 'Désactiver la synchronisation cloud automatique ? L\'application fonctionnera exclusivement hors ligne sans envoi distant.'
                              : 'Activer la synchronisation cloud automatique ?',
                          onChanged: widget.canWrite
                              ? (enabled) {
                                  context.read<SettingsBloc>().add(
                                        SettingsSyncToggled(enabled),
                                      );
                                }
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Local Backup
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sauvegarde locale de la base SQLite', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Exportez un fichier de sauvegarde chiffré pour conserver vos données en sécurité hors ligne.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            FilledButton.icon(
                              onPressed: () =>
                                  _exportBackup(context, config.shop.name),
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Exporter (.venteapp)'),
                            ),
                            if (widget.canWrite)
                              OutlinedButton.icon(
                                onPressed: () => _restoreBackup(context),
                                icon: const Icon(Icons.restore_outlined),
                                label: const Text('Restaurer (.venteapp)'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Google Drive Backup
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.add_to_drive, color: Colors.blue),
                            const SizedBox(width: AppSpacing.xs),
                            Text('Sauvegarde Cloud Google Drive', style: theme.textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _driveEmail != null
                              ? 'Compte connecté : $_driveEmail'
                              : 'Aucun compte Google Drive connecté.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (_driveEmail == null)
                          FilledButton.icon(
                            onPressed: _isDriveLoading
                                ? null
                                : () async {
                                    setState(() => _isDriveLoading = true);
                                    try {
                                      final drive = sl<GoogleDriveBackupService>();
                                      final account = await drive.signIn();
                                      if (context.mounted) {
                                        await _loadDriveState();
                                        if (context.mounted) {
                                          ActionFeedback.showSuccessToast(
                                            context,
                                            'Compte Google Drive connecté : $account',
                                          );
                                        }
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        final msg = e.toString()
                                            .replaceAll('Exception: ', '')
                                            .replaceAll('StateError: ', '');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(msg),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    } finally {
                                      if (mounted) {
                                        setState(() => _isDriveLoading = false);
                                      }
                                    }
                                  },
                            icon: _isDriveLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.login),
                            label: Text(_isDriveLoading ? 'Connexion en cours...' : 'Connecter Google Drive'),
                          )
                        else
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _isDriveLoading
                                    ? null
                                    : () => _uploadToDrive(context, config.shop.name),
                                icon: const Icon(Icons.cloud_upload_outlined),
                                label: const Text('Sauvegarder maintenant'),
                              ),
                              OutlinedButton(
                                onPressed: _isDriveLoading
                                    ? null
                                    : () async {
                                        final ok = await SettingsConfirmation.confirm(
                                          context,
                                          title: 'Déconnexion Google Drive',
                                          message: 'Déconnecter votre compte Google Drive de cette boutique ?',
                                          confirmLabel: 'Déconnecter',
                                          isDestructive: true,
                                        );
                                        if (!ok || !context.mounted) return;
                                        setState(() => _isDriveLoading = true);
                                        try {
                                          final drive = sl<GoogleDriveBackupService>();
                                          await drive.signOut();
                                          if (context.mounted) {
                                            await _loadDriveState();
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(
                                                  content: Text('Compte Google Drive déconnecté.'),
                                                ),
                                              );
                                            }
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(() => _isDriveLoading = false);
                                          }
                                        }
                                      },
                                child: const Text('Déconnecter'),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Switch(
                                    value: _driveAutoBackup,
                                    onChanged: (val) async {
                                      final drive = sl<GoogleDriveBackupService>();
                                      await drive.setAutoBackupEnabled(val);
                                      await _loadDriveState();
                                    },
                                  ),
                                  const Text('Auto-backup'),
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
}
