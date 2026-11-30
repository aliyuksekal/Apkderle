import '../../core/i18n.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/cities.dart';
import '../app_scope.dart';
import '../widgets.dart';

/// Şehir seçimi: elle liste (konum zorunlu değil) veya "Konumumu kullan".
class CityPickerScreen extends StatefulWidget {
  const CityPickerScreen({super.key});

  @override
  State<CityPickerScreen> createState() => _CityPickerScreenState();
}

class _CityPickerScreenState extends State<CityPickerScreen> {
  String query = '';
  bool locating = false;
  String? error;

  Future<void> _useLocation() async {
    setState(() {
      locating = true;
      error = null;
      accuracy = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw tx(
          'Telefonun konum özelliği kapalı. Açıp tekrar deneyin ya da listeden şehrinizi seçin.',
        );
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw tx('Konum izni verilmedi. Listeden şehrinizi seçebilirsiniz.');
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        // Yaklaşık konum izni verildiyse tam konumu iste (Android 12+).
        final acc = await Geolocator.getLocationAccuracy();
        if (acc == LocationAccuracyStatus.reduced) {
          await Geolocator.requestPermission();
        }
      }
      final pos = await _precisePosition();
      if (!mounted) return;
      // Konum yalnızca cihazda saklanır; hiçbir sunucuya gönderilmez.
      await context.settings.setGps(pos.latitude, pos.longitude);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(
        () => error = e is String
            ? e
            : tx(
                'Konum alınamadı. Açık alanda tekrar deneyin ya da listeden şehrinizi seçin.',
              ),
      );
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  double? accuracy;

  /// GPS uydularından nokta atışı konum: en fazla 40 sn dinler, doğruluk
  /// 30 m'nin altına inince hemen durur; olmazsa en iyi ölçümü kullanır.
  Future<Position> _precisePosition() async {
    Position? best;
    final done = Completer<Position>();
    final sub =
        Geolocator.getPositionStream(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            intervalDuration: const Duration(seconds: 1),
            forceLocationManager: false,
          ),
        ).listen(
          (p) {
            if (best == null || p.accuracy < best!.accuracy) best = p;
            if (mounted) setState(() => accuracy = best!.accuracy);
            if (p.accuracy <= 30 && !done.isCompleted) done.complete(p);
          },
          onError: (Object e) {
            if (!done.isCompleted) done.completeError(e);
          },
        );
    try {
      return await done.future.timeout(
        const Duration(seconds: 40),
        onTimeout: () async {
          if (best != null) return best!;
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) return last;
          throw tx(
            'Konum alınamadı. Açık alanda tekrar deneyin ya da listeden şehrinizi seçin.',
          );
        },
      );
    } finally {
      await sub.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = searchCities(query);
    final current = context.settings.cityName;
    return Scaffold(
      appBar: AppBar(title: Text(tx('Şehir Seçimi'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(68),
                    ),
                    onPressed: locating ? null : _useLocation,
                    icon: locating
                        ? const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : const Icon(Icons.my_location_rounded, size: 30),
                    label: Text(
                      !locating
                          ? tx('Konumumu Kullan')
                          : accuracy == null
                          ? tx('Uydular aranıyor…')
                          : tx('Konum bulunuyor… ±{0} m', [accuracy!.round()]),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    NoticeBox(text: error!, warning: true),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    style: Theme.of(context).textTheme.titleMedium,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded, size: 30),
                      hintText: tx('Şehir ara (ör. İzmir)'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 18,
                        horizontal: 16,
                      ),
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text(
                        tx('Şehir bulunamadı'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    )
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final c = list[i];
                        final sel = c.name == current;
                        return ListTile(
                          minTileHeight: 64,
                          title: Text(c.name),
                          trailing: sel
                              ? const Icon(Icons.check_circle_rounded, size: 30)
                              : null,
                          selected: sel,
                          onTap: () async {
                            await context.settings.setCity(c.name);
                            if (context.mounted) Navigator.pop(context);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
