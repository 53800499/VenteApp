import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection_container.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../../help/presentation/widgets/module_help_button.dart';
import '../../domain/usecases/settings_usecases.dart';
import '../bloc/settings_bloc.dart';
import 'settings_hub_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.session});

  final AuthSession session;

  bool get _canRead => PermissionGuard.can(
        session.user.permissions,
        Permission.settingsRead,
      );

  bool get _canWrite => PermissionGuard.can(
        session.user.permissions,
        Permission.settingsWrite,
      );

  @override
  Widget build(BuildContext context) {
    ensureSettingsDependencies();

    if (!_canRead) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Paramètres'),
          actions: const [ModuleHelpButton(articleId: 'settings_security')],
        ),
        body: const Center(
          child: Text('Vous n\'avez pas accès aux paramètres.'),
        ),
      );
    }

    return BlocProvider(
      create: (_) => SettingsBloc(
        getConfiguration: sl<GetShopConfiguration>(),
        updateConfiguration: sl<UpdateShopConfiguration>(),
        recordBackup: sl<RecordShopBackup>(),
        updateSyncSettings: sl<UpdateShopSyncSettings>(),
        shopId: session.shop.id,
      )..add(const SettingsLoadRequested()),
      child: SettingsHubPage(canWrite: _canWrite, session: session),
    );
  }
}
