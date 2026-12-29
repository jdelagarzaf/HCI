import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relook/data.dart';
import 'package:relook/guardaroba.dart';
import 'package:relook/home.dart';
import 'package:relook/main.dart';
import 'package:relook/ui.dart';

void main() {
  _barra();
  testWidgets('season change is confirmed without the tab bar on top', (w) async {
    w.view.physicalSize = const Size(390, 844);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    Future<void> attendi() async {
      for (var i = 0; i < 8; i++) {
        await w.pump(const Duration(milliseconds: 300));
      }
    }

    dettaglio = (_) => const SizedBox();
    apriProfilo = () {};
    app.reset();
    app.avviato = true;
    await w.pumpWidget(const RelookApp());
    vaiTab(1);
    await attendi();
    await w.tap(find.text('Cambio di stagione'));
    await attendi();
    expect(find.byType(CambioStagione), findsOneWidget);
    final via = {for (final c in app.capi) if (c.stag.isNotEmpty && !c.stag.contains(app.stagioneOra())) c.id};
    expect(via, isNotEmpty);
    await w.tapAt(w.getCenter(find.text('Conferma')));
    await attendi();
    expect(find.byType(CambioStagione), findsNothing);
    expect({for (final c in app.capi) if (c.deposito) c.id}, via);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  testWidgets('changing the occasion updates title and outfits without errors', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Oggi()));
    await w.pump(const Duration(seconds: 1));
    expect(w.takeException(), isNull);
    for (final o in ['Ufficio', 'Festa', 'Sport']) {
      app.act(() => app.occ = o);
      await w.pump();
      expect(w.takeException(), isNull);
      await w.pump(const Duration(seconds: 1));
      expect(find.text(o), findsOneWidget);
    }
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  testWidgets('manual editing lists garments and the Nessuno option', (w) async {
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: ModificaManuale(app.proposte().first)));
    await w.pump(const Duration(seconds: 2));
    expect(w.takeException(), isNull);
    expect(find.text('Nessuno'), findsWidgets);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
}

void _barra() => testWidgets('tab bar shows after leaving onboarding', (w) async {
      dettaglio = (_) => const SizedBox();
      apriProfilo = () {};
      app.avviato = false;
      await w.pumpWidget(const RelookApp());
      await w.pump(const Duration(seconds: 3));
      await w.pump(const Duration(seconds: 1));
      nav.currentState!.pushAndRemoveUntil(PageRouteBuilder(settings: const RouteSettings(name: 'bar'), pageBuilder: (_, _, _) => const SizedBox()), (_) => false);
      for (var i = 0; i < 8; i++) {
        await w.pump(const Duration(milliseconds: 300));
      }
      final h = w.view.physicalSize.height / w.view.devicePixelRatio;
      expect(w.getTopLeft(find.text('Guardaroba')).dy, lessThan(h));
      await w.pumpWidget(const SizedBox());
      await w.pump(const Duration(seconds: 5));
    });
