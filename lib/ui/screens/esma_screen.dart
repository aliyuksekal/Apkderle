import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/esma.dart';
import '../../core/i18n.dart';

/// Günün Esması: 5 saniye görünür, dokununca hemen kapanır.
class EsmaScreen extends StatefulWidget {
  const EsmaScreen({super.key, required this.esma, this.seconds = 5});
  final EsmaName esma;
  final int seconds;

  /// Bugün gösterilmediyse gösterir.
  static Future<void> maybeShow(
    BuildContext context,
    Future<int?> Function() take,
  ) async {
    final i = await take();
    if (i == null || !context.mounted) return;
    final e = await Esma.at(i);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => EsmaScreen(esma: e),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  State<EsmaScreen> createState() => _EsmaScreenState();
}

class _EsmaScreenState extends State<EsmaScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  )..forward();
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _close();
    });
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final e = widget.esma;
    return Scaffold(
      backgroundColor: cs.primary,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              children: [
                Text(
                  tx('Günün Esması • {0}/99', [e.number]),
                  style: t.titleLarge!.copyWith(color: cs.secondary),
                ),
                Expanded(
                  child: Center(
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              e.arabic,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 76,
                                height: 1.6,
                                color: cs.secondary,
                              ),
                            ),
                          ),
                          if (e.name.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              e.name,
                              textAlign: TextAlign.center,
                              style: t.displaySmall!.copyWith(
                                color: cs.onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Text(
                            e.meaning,
                            textAlign: TextAlign.center,
                            style: t.headlineSmall!.copyWith(
                              color: cs.onPrimary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: 1 - _c.value,
                      minHeight: 8,
                      color: cs.secondary,
                      backgroundColor: cs.onPrimary.withValues(alpha: .2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tx('Kapatmak için dokunun'),
                  style: t.bodyLarge!.copyWith(
                    color: cs.onPrimary.withValues(alpha: .8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
