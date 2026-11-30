import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../app_scope.dart';

/// Dil seçimi. İlk açılışta da gösterilir.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key, this.firstRun = false});
  final bool firstRun;

  @override
  Widget build(BuildContext context) {
    final s = context.settings;
    final current = s.appLang;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: firstRun ? null : AppBar(title: Text(tx('Dil'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (firstRun) ...[
              const SizedBox(height: 8),
              const Icon(Icons.language_rounded, size: 56),
              const SizedBox(height: 8),
              Text(
                tx('Dil seçin'),
                textAlign: TextAlign.center,
                style: t.headlineMedium,
              ),
              const SizedBox(height: 16),
            ],
            for (final l in AppLang.values)
              Card(
                child: ListTile(
                  minTileHeight: 72,
                  title: Text(
                    l.nativeName,
                    style: t.titleLarge,
                    textDirection: l.rtl
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                  ),
                  trailing: l == current
                      ? const Icon(Icons.check_circle_rounded, size: 32)
                      : null,
                  onTap: () async {
                    await s.setAppLang(l);
                    if (!firstRun && context.mounted) {
                      Navigator.of(context).maybePop();
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
