import 'package:flutter/material.dart';

import '../../../../shared/widgets/desktop_shell_scope.dart';
import '../pages/help_article_page.dart';

/// Ouvre le guide pas à pas d'un module depuis sa barre d'outils.
/// Masqué automatiquement dans le shell Desktop où [DesktopBreadcrumbHeader]
/// porte déjà le bouton d'aide du module.
class ModuleHelpButton extends StatelessWidget {
  const ModuleHelpButton({
    super.key,
    required this.articleId,
    this.tooltip = 'Guide utilisateur',
    this.forceShow = false,
  });

  final String articleId;
  final String tooltip;
  final bool forceShow;

  @override
  Widget build(BuildContext context) {
    if (!forceShow && DesktopShellScope.isActive(context)) {
      return const SizedBox.shrink();
    }

    return IconButton(
      icon: const Icon(Icons.menu_book_outlined),
      tooltip: tooltip,
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HelpArticlePage(articleId: articleId),
          ),
        );
      },
    );
  }
}
