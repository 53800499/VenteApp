import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../app/theme/app_tokens.dart';
import '../../../../../shared/components/app_page_container.dart';
import '../../../../auth/domain/entities/auth_entities.dart';
import '../../bloc/settings_bloc.dart';
import '../../../domain/entities/settings_entities.dart';
import '../../widgets/settings_confirmation.dart';

class CashRegisterSettingsPage extends StatefulWidget {
  const CashRegisterSettingsPage({
    super.key,
    required this.session,
    required this.canWrite,
  });

  final AuthSession session;
  final bool canWrite;

  @override
  State<CashRegisterSettingsPage> createState() => _CashRegisterSettingsPageState();
}

class _CashRegisterSettingsPageState extends State<CashRegisterSettingsPage> {
  int? _draftAllowedDiscrepancyFcfa;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion de Caisse'),
      ),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listenWhen: (prev, curr) => prev.isSaving && !curr.isSaving,
        listener: (context, state) {
          if (_draftAllowedDiscrepancyFcfa != null) {
            setState(() => _draftAllowedDiscrepancyFcfa = null);
          }
        },
        builder: (context, state) {
          final config = state.configuration;
          final isCashActive = config?.commerce.isModuleActive('CASH_SESSIONS') ?? true;
          final requireOpeningSession = config?.commerce.requireOpeningSession ?? true;
          final allowedDiscrepancyFcfa =
              _draftAllowedDiscrepancyFcfa ?? config?.commerce.allowedDiscrepancyFcfa ?? 500;
          final discrepancyAction = config?.commerce.discrepancyAction ?? 'reason';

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
                      Icon(Icons.point_of_sale_outlined, size: 32, color: theme.colorScheme.primary),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contrôle de Caisse & Écarts',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Règles d\'ouverture/clôture de session, solde de départ et tolérances d\'écart de caisse.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Module Activity Card
                Card(
                  color: isCashActive
                      ? theme.colorScheme.surface
                      : theme.colorScheme.errorContainer.withValues(alpha: 0.2),
                  child: SettingsSwitchListTile(
                    secondary: Icon(
                      Icons.power_settings_new,
                      color: isCashActive ? Colors.green : theme.colorScheme.error,
                    ),
                    title: const Text(
                      'Activité du Module Sessions de Caisse',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      isCashActive
                          ? 'Module actif : l\'ouverture et clôture de session de caisse avec comptage sont actives'
                          : 'Module désactivé : le suivi strict des entrées/sorties de fond de caisse est restreint',
                    ),
                    value: isCashActive,
                    confirmationTitle: 'Activité Sessions de Caisse',
                    confirmationMessage: isCashActive
                        ? 'Désactiver le module Sessions de Caisse ? Les comptages d\'ouverture/fermeture ne seront plus requis.'
                        : 'Activer le module Sessions de Caisse ?',
                    onChanged: widget.canWrite
                        ? (val) {
                            context.read<SettingsBloc>().add(
                                  SettingsModuleActivityToggled(
                                    moduleKey: 'CASH_SESSIONS',
                                    enabled: val,
                                  ),
                                );
                          }
                        : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                Card(
                  child: Column(
                    children: [
                      SettingsSwitchListTile(
                        title: const Text('Ouverture et clôture de caisse obligatoires'),
                        subtitle: const Text('Bloque les encaissements si aucune session n\'est ouverte'),
                        value: requireOpeningSession,
                        confirmationTitle: 'Sessions obligatoires',
                        confirmationMessage: requireOpeningSession
                            ? 'Rendre l\'ouverture de session facultative pour les ventes ?'
                            : 'Rendre l\'ouverture de session obligatoire avant toute vente ?',
                        onChanged: widget.canWrite
                            ? (v) {
                                context.read<SettingsBloc>().add(
                                      SettingsOptionUpdated(
                                        input: UpdateShopSettingsInput(requireOpeningSession: v),
                                        successMessage: v
                                            ? 'Ouverture de caisse obligatoire activée.'
                                            : 'Ouverture de caisse rendue facultative.',
                                      ),
                                    );
                              }
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Écart de caisse toléré', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Tolérance maximale sur le solde de clôture : $allowedDiscrepancyFcfa FCFA',
                          style: theme.textTheme.bodyMedium,
                        ),
                        Slider(
                          value: allowedDiscrepancyFcfa.toDouble().clamp(0, 5000),
                          min: 0,
                          max: 5000,
                          divisions: 50,
                          label: '$allowedDiscrepancyFcfa FCFA',
                          onChanged: widget.canWrite
                              ? (v) => setState(() => _draftAllowedDiscrepancyFcfa = v.round())
                              : null,
                          onChangeEnd: widget.canWrite
                              ? (v) {
                                  final value = v.round();
                                  context.read<SettingsBloc>().add(
                                        SettingsOptionUpdated(
                                          input: UpdateShopSettingsInput(allowedDiscrepancyFcfa: value),
                                          successMessage: 'Écart de caisse toléré fixé à $value FCFA.',
                                        ),
                                      );
                                }
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text('En cas de dépassement de l\'écart :', style: theme.textTheme.bodyMedium),
                        SettingsRadioListTile<String>(
                          title: const Text('Demander un motif détaillé au caissier'),
                          value: 'reason',
                          groupValue: discrepancyAction,
                          confirmationTitle: 'Action écart de caisse',
                          confirmationMessage: 'Appliquer l\'action "Demander un motif détaillé au caissier" ?',
                          onChanged: widget.canWrite
                              ? (v) {
                                  context.read<SettingsBloc>().add(
                                        SettingsOptionUpdated(
                                          input: UpdateShopSettingsInput(discrepancyAction: v),
                                          successMessage: 'Action écart : Justification détaillée requise.',
                                        ),
                                      );
                                }
                              : null,
                        ),
                        SettingsRadioListTile<String>(
                          title: const Text('Demander la validation immédiate du patron/gérant'),
                          value: 'admin_approval',
                          groupValue: discrepancyAction,
                          confirmationTitle: 'Action écart de caisse',
                          confirmationMessage: 'Exiger la validation immédiate du patron ou gérant en cas d\'écart ?',
                          onChanged: widget.canWrite
                              ? (v) {
                                  context.read<SettingsBloc>().add(
                                        SettingsOptionUpdated(
                                          input: UpdateShopSettingsInput(discrepancyAction: v),
                                          successMessage: 'Action écart : Validation patron/gérant requise.',
                                        ),
                                      );
                                }
                              : null,
                        ),
                        SettingsRadioListTile<String>(
                          title: const Text('Bloquer la clôture tant que l\'erreur persiste'),
                          value: 'block_closing',
                          groupValue: discrepancyAction,
                          confirmationTitle: 'Action écart de caisse',
                          confirmationMessage: 'Bloquer strictement la clôture de caisse en cas de dépassement d\'écart ?',
                          onChanged: widget.canWrite
                              ? (v) {
                                  context.read<SettingsBloc>().add(
                                        SettingsOptionUpdated(
                                          input: UpdateShopSettingsInput(discrepancyAction: v),
                                          successMessage: 'Action écart : Clôture bloquée en cas d\'erreur.',
                                        ),
                                      );
                                }
                              : null,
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
