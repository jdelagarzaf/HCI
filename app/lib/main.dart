import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter, PointerDeviceKind;
import 'package:flutter/material.dart';
import 'data.dart';
import 'guardaroba.dart';
import 'home.dart';
import 'ia.dart';
import 'icons.dart';
import 'js.dart';
import 'onboarding.dart';
import 'ponte.dart';
import 'profilo.dart';
import 'shopping.dart';
import 'aggiungi.dart';
import 'crea.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  app.load();
  Ia.load();
  dettaglio = (c) => DettaglioCapo(c);
  apriProfilo = () => go(const Profilo(), bar: false);
  apriNotifiche = () => go(const CentroNotifiche(), bar: false);
  await leggiEnv();
  ascolta();
  unawaited(js('photos').then((s) {
    leggiFoto(s);
    fotoLette = true;
    app.save();
  }).catchError((_) {
    if (app.capi.any((c) => c.foto)) toast('Non riesco a leggere le foto dei tuoi capi. Prova a ricaricare', icon: L.triangleAlert);
  }));
  runApp(const RelookApp());
  unawaited(app.aggiornaMeteo());
  Timer.periodic(const Duration(minutes: 15), (_) => app.aggiornaMeteo().ignore());
  WidgetsBinding.instance.addPostFrameCallback((_) => invia({'type': 'ready'}));
}

final tab = ValueNotifier(0);
final _barra = ValueNotifier(false);

/// Tab bar follows the top route. The stack is tracked here because `pushAndRemoveUntil` reports removals after the push.
class _Osserva extends NavigatorObserver {
  final _pila = <Route>[];
  void _up() => WidgetsBinding.instance.addPostFrameCallback((_) => _barra.value = _pila.lastOrNull?.settings.name == 'bar');
  @override
  void didPush(Route r, Route? p) => {_pila.add(r), _up()};
  @override
  void didPop(Route r, Route? p) => {_pila.remove(r), _up()};
  @override
  void didRemove(Route r, Route? p) => {_pila.remove(r), _up()};
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    final i = _pila.indexWhere((r) => r == oldRoute);
    if (newRoute != null) i < 0 ? _pila.add(newRoute) : _pila[i] = newRoute;
    _up();
  }
}

void vaiTab(int i) {
  casaBase();
  tab.value = i;
}

class RelookApp extends StatefulWidget {
  const RelookApp({super.key});
  @override
  State<RelookApp> createState() => _RelookAppState();
}

class _RelookAppState extends State<RelookApp> with WidgetsBindingObserver {
  final _oss = _Osserva();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    apri = (w) {
      if (!app.avviato) return;
      final p = [...negozio, ...negozioUomo].where((x) => x.id == w).firstOrNull; // a garment touched in the 3D store
      if (p != null) {
        vaiTab(2);
        return apriProdotto(p);
      }
      vaiTab(w == 'oggi' ? 0 : 1);
      if (w == 'stagione') go(const CambioStagione(), bar: false);
      if (w == 'fermi') go(const CapiFermi());
      if (w == 'lavare') go(const DaLavare());
    };
  }

  @override
  void didChangeMetrics() => leggiEnv().then((_) => mounted ? setState(() {}) : null);
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => s == AppLifecycleState.resumed ? app.aggiornaMeteo().ignore() : null;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Relook',
        debugShowCheckedModeBanner: false,
        navigatorKey: nav,
        navigatorObservers: [_oss],
        scrollBehavior: const _Scorri(),
        theme: ThemeData(fontFamily: 'DM Sans', scaffoldBackgroundColor: C.bg, colorScheme: ColorScheme.fromSeed(seedColor: C.bordeaux, surface: C.bg), splashFactory: NoSplash.splashFactory, textSelectionTheme: const TextSelectionThemeData(selectionColor: Color(0x446b1937), selectionHandleColor: C.bordeaux)),
        onGenerateRoute: (s) => PageRouteBuilder(settings: RouteSettings(name: app.avviato ? 'bar' : 'full'), pageBuilder: (_, _, _) => app.avviato ? const Radice() : const Splash()),
        builder: (c, child) {
          var mq = MediaQuery.of(c);
          // Phones only: iOS ignores the manifest lock, so the app turns itself back to portrait.
          final giro = !sim && mq.size.width > mq.size.height && mq.size.height < 600 ? giri() : 0;
          if (giro != 0) mq = mq.copyWith(size: mq.size.flipped, padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero);
          final w = min(mq.size.width, 520.0), s = (w / 402).clamp(.82, 1.18), size = Size(w / s, mq.size.height / s);
          EdgeInsets k(EdgeInsets e) => EdgeInsets.fromLTRB(0, max(e.top, safeTop) / s, 0, max(e.bottom, safeBottom) / s);
          final kb = mq.viewInsets.bottom / s, pad = k(mq.padding);
          return RotatedBox(quarterTurns: giro, child: ColoredBox(
            color: C.bg,
            child: Center(
              child: SizedBox(
                width: w,
                height: mq.size.height,
                child: ClipRect(
                  child: FittedBox(
                    fit: BoxFit.fill,
                    child: SizedBox.fromSize(
                      size: size,
                      child: MediaQuery(
                        data: mq.copyWith(size: size, padding: pad, viewPadding: pad, viewInsets: EdgeInsets.only(bottom: kb), textScaler: mq.textScaler.clamp(maxScaleFactor: 1.15)),
                        child: Material(type: MaterialType.transparency, child: Stack(children: [
                          Positioned.fill(child: child!),
                          if (kb == 0) Sfuma(h: max(pad.bottom + 3, 12) + 57),
                          if (kb == 0) TabBarV(bottom: pad.bottom),
                          ValueListenableBuilder(valueListenable: _barra, builder: (_, b, _) => AvvisoView(bottom: (b ? 76 : 20) + pad.bottom + kb)),
                        ])),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
        },
      );
}

class _Scorri extends MaterialScrollBehavior {
  const _Scorri();
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
  @override
  Widget buildScrollbar(BuildContext c, Widget w, ScrollableDetails d) => w;
  @override
  Widget buildOverscrollIndicator(BuildContext c, Widget w, ScrollableDetails d) => w;
}

class Radice extends StatelessWidget {
  const Radice({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: tab,
        builder: (_, i, _) => Stack(children: [
          for (final (k, w) in const [Oggi(), Guardaroba(), Shopping()].indexed)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: k != i,
                child: AnimatedOpacity(opacity: k == i ? 1 : 0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut, child: AnimatedSlide(offset: Offset((k - i).sign * .06, 0), duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic, child: TickerMode(enabled: k == i, child: w))),
              ),
            ),
        ]),
      );
}

/// The page melts away behind the tab bar: blur and page colour grow towards the bottom edge.
/// Real phones get the colour only, for the same reason as [Vetro].
class Sfuma extends StatelessWidget {
  final double h;
  const Sfuma({super.key, required this.h});
  @override
  Widget build(BuildContext context) => Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: h,
        child: IgnorePointer(
          child: ListenableBuilder(
            listenable: Listenable.merge([_barra, _menu]),
            builder: (_, _) {
              final on = _barra.value && _menu.value == null;
              return Stack(children: [
                if (sim && on)
                  for (final (k, s) in const [(0.0, .8), (.16, 1.2), (.32, 1.8), (.48, 2.6), (.64, 3.6), (.8, 5.0)]) // each strip blurs again what the ones above it already blurred
                    Positioned(left: 0, right: 0, bottom: 0, top: h * k, child: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: s, sigmaY: s), child: const SizedBox.expand()))),
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: on ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [for (final o in const [0.0, .35, .75, .96]) C.bg.withValues(alpha: o)]))),
                  ),
                ),
              ]);
            },
          ),
        ),
      );
}

class TabBarV extends StatelessWidget {
  final double bottom;
  const TabBarV({super.key, required this.bottom});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([_barra, tab]),
        builder: (_, _) {
          final on = _barra.value, i = tab.value;
          return AnimatedPositioned(
            duration: const Duration(milliseconds: 460),
            curve: on ? const Molla(.85) : Curves.easeInCubic,
            left: 0,
            right: 0,
            bottom: on ? max(bottom + 3, 12) : -90,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Vetro(
                child: SizedBox(
                  width: 256,
                  height: 57,
                  child: Stack(children: [
                    AnimatedPositioned(duration: const Duration(milliseconds: 520), curve: molla, left: 6 + i * 81.5, top: 6, width: 80, height: 43, child: const DecoratedBox(decoration: BoxDecoration(color: C.bordeaux, borderRadius: BorderRadius.all(Radius.circular(22))))),
                    Row(children: [
                      const SizedBox(width: 5),
                      for (final (k, l) in const ['Oggi', 'Guardaroba', 'Shopping'].indexed)
                        Tap(
                          scala: .9,
                          label: l,
                          onTap: () => vaiTab(k),
                          child: SizedBox(
                            width: 81.5,
                            height: 55,
                            child: TweenAnimationBuilder(
                              tween: ColorTween(end: k == i ? const Color(0xfffff8ef) : Colors.black),
                              duration: const Duration(milliseconds: 260),
                              builder: (_, col, _) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                SizedBox(
                                  height: 23,
                                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                                    k == 0 ? iconaOggi(col!) : k == 1 ? iconaGruccia(col!) : Icon(L.shoppingBag, size: 22, color: col),
                                  ]),
                                ),
                                Text(l, style: t(11, 500, col!).copyWith(height: 1.15)),
                              ]),
                            ),
                          ),
                        ),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(width: 14),
              Tap(scala: .86, label: 'Aggiungi', onTap: () => menuPiu(bottom), child: Vetro(child: SizedBox(width: 57, height: 57, child: ValueListenableBuilder(valueListenable: _menu, builder: (_, m, _) => AnimatedRotation(turns: m == null ? 0 : .125, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, child: const Icon(L.plus, size: 27, color: Colors.black)))))),
            ]),
          );
        },
      );
}

final _menu = ValueNotifier<Route?>(null);

/// "+" menu growing out of its button. The bar stays above it, so a second tap closes it.
void menuPiu(double bottom) {
  final m = _menu.value;
  if (m != null) return m.isCurrent ? nav.currentState!.pop() : null;
  final r = _rottaPiu(bottom);
  _menu.value = r;
  nav.currentState!.push(r).whenComplete(() => _menu.value = null);
}

Route _rottaPiu(double bottom) => PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Chiudi',
      barrierColor: const Color(0x4a2a1a1a),
      settings: const RouteSettings(name: 'bar'),
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (c, a, _) {
        Widget v(IconData i, String s, VoidCallback f) => Tap(
              onTap: () {
                Navigator.pop(c);
                f();
              },
              child: SizedBox(height: 50, child: Row(children: [Icon(i, size: 21, color: C.bordeaux), const SizedBox(width: 17), Text(s, style: t(15, 600, const Color(0xff2a1016)))])),
            );
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.only(right: 32, bottom: bottom + 70),
            child: ScaleTransition(
              alignment: const Alignment(.8, 1),
              scale: Tween(begin: .3, end: 1.0).animate(CurvedAnimation(parent: a, curve: molla, reverseCurve: Curves.easeIn)),
              child: FadeTransition(
                opacity: CurvedAnimation(parent: a, curve: const Interval(0, .4)),
                child: Vetro(
                  r: 30,
                  tinta: const Color(0xb0fff6ee),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 268,
                      padding: const EdgeInsets.fromLTRB(24, 16, 20, 10),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Aggiungi un capo al guardaroba', style: t(12, 500, C.testo)),
                        v(L.camera, 'Scatta una foto', () => go(const Aggiungi(), bar: false)),
                        v(L.image, 'Scegli dalla galleria', daGalleria),
                        v(L.link, 'Incolla un link', incollaLink),
                        const Divider(color: C.bordo, height: 14),
                        Text('Nuovo look', style: t(12, 500, C.testo)),
                        v(L.layers, 'Crea un outfit', () => go(const CreaOccasione(), bar: false)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionsBuilder: (_, _, _, w) => w,
    );
