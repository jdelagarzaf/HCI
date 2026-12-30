import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'data.dart';
import 'icons.dart';
import 'ponte.dart' show sim;

abstract final class C {
  static const bg = Color(0xfffffcf7), crema = Color(0xfff8f1e7), bordeaux = Color(0xff6b1937), scuro = Color(0xff450d1d), testo = Color(0xff6b5458), teal = Color(0xff19615c), giallo = Color(0xfffae59b), giallino = Color(0xfffff4dd), bordo = Color(0xffd9c5bd), linea = Color(0xffece2d8);
}

TextStyle t(double s, [int w = 400, Color c = C.scuro]) => TextStyle(fontFamily: 'DM Sans', fontSize: s, fontWeight: FontWeight.values[w ~/ 100 - 1], color: c, height: 1.3, letterSpacing: 0);
final titolo = t(27, 700);

/// Everything that moves in the app shares this critically-damped-ish spring.
class Molla extends Curve {
  const Molla([this.damp = .78]);
  final double damp;
  @override
  double transformInternal(double x) {
    const w = 9.5;
    final wd = w * sqrt(1 - damp * damp);
    return 1 - exp(-damp * w * x) * (cos(wd * x) + damp * w / wd * sin(wd * x)) * (1 - x * .0);
  }
}

const molla = Molla(), mollaDolce = Molla(.95);
const _shadow = [BoxShadow(color: Color(0x1f450d1d), blurRadius: 5, offset: Offset(0, 3))];
const ombra = [BoxShadow(color: Color(0x14450d1d), blurRadius: 14, offset: Offset(0, 5))];

/// The back swipe starts within 32 px of the edge instead of 20: Flutter widens it by the left padding, which the page itself must not see.
class _Pagina<R> extends CupertinoPageRoute<R> {
  _Pagina({required super.builder, super.settings});
  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final m = MediaQuery.of(context);
    return MediaQuery(data: m.copyWith(padding: m.padding.copyWith(left: 32)), child: Builder(builder: (c) => super.buildTransitions(c, animation, secondaryAnimation, MediaQuery(data: m, child: child))));
  }
}

final nav = GlobalKey<NavigatorState>();
Future<R?> go<R>(Widget w, {bool bar = true, bool replace = false}) {
  final r = _Pagina<R>(builder: (_) => w, settings: RouteSettings(name: bar ? 'bar' : 'full'));
  return replace ? nav.currentState!.pushReplacement(r) : nav.currentState!.push(r);
}

void indietro([Object? v]) => nav.currentState!.maybePop(v);
void casaBase() => nav.currentState!.popUntil((r) => r.isFirst);

/// Press feedback with spring back; the base of every button.
class Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap, onLong;
  final double scala;
  final String? label;
  const Tap({super.key, required this.child, this.onTap, this.onLong, this.scala = .95, this.label});
  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> with SingleTickerProviderStateMixin {
  late final a = AnimationController.unbounded(vsync: this, value: 1);
  void _to(double v) => a.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 520, damping: 22), a.value, v, a.velocity));
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: widget.onTap != null,
        label: widget.label,
        onTap: widget.onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTap == null ? null : (_) => _to(widget.scala),
          onTapUp: widget.onTap == null ? null : (_) => _to(1),
          onTapCancel: widget.onTap == null ? null : () => _to(1),
          onTap: widget.onTap,
          onLongPress: widget.onLong,
          child: ScaleTransition(scale: a, child: widget.child),
        ),
      );
}

/// Staggered entrance: fade + rise.
class In extends StatefulWidget {
  final Widget child;
  final int i;
  final double dy, da;
  const In({super.key, required this.child, this.i = 0, this.dy = 18, this.da = 1});
  @override
  State<In> createState() => _InState();
}

class _InState extends State<In> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late final m = CurvedAnimation(parent: a, curve: mollaDolce);
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 40 + min(widget.i, 12) * 45), () => mounted ? a.forward() : null);
  }

  @override
  void dispose() {
    m.dispose();
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: m,
        child: widget.child,
        builder: (_, c) => Opacity(opacity: m.value.clamp(0, 1), child: Transform.translate(offset: Offset(0, (1 - m.value) * widget.dy), child: widget.da == 1 ? c : Transform.scale(scale: widget.da + (1 - widget.da) * m.value, child: c))),
      );
}

enum Tono { pieno, chiaro, verde, vuoto }

class Btn extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final Tono tono;
  final double h, fs;
  const Btn(this.text, {super.key, this.icon, this.onTap, this.tono = Tono.pieno, this.h = 50, this.fs = 14});
  @override
  Widget build(BuildContext context) {
    final p = tono == Tono.pieno || tono == Tono.verde, col = p ? const Color(0xfffff8ef) : C.scuro;
    return Tap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        height: h,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: (switch (tono) { Tono.pieno => C.bordeaux, Tono.verde => C.teal, Tono.chiaro => C.crema, _ => C.bg }).withValues(alpha: onTap == null ? .45 : 1), borderRadius: BorderRadius.circular(h / 2), border: p ? null : Border.all(color: C.bordo)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: fs + 3, color: p ? col : C.bordeaux), const SizedBox(width: 8)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(fs, 600, col))),
        ]),
      ),
    );
  }
}

class Tondo extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double s;
  final Color bg, fg, bordo;
  final String label;
  const Tondo(this.icon, {super.key, this.onTap, this.s = 49, this.bg = C.crema, this.fg = C.bordeaux, this.bordo = C.bordo, required this.label});
  @override
  Widget build(BuildContext context) => Tap(
        scala: .88,
        label: label,
        onTap: onTap,
        child: AnimatedContainer(duration: const Duration(milliseconds: 260), width: s, height: s, decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: bordo)), child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: molla), child: c), child: Icon(icon, key: ValueKey(icon), size: s * .38, color: fg))),
      );
}

/// Send button of a text field: grey while there is nothing to send, then bordeaux.
class Invio extends StatelessWidget {
  final TextEditingController c;
  final String label;
  final ValueChanged<String> onTap;
  const Invio(this.c, this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: c, builder: (_, v, _) {
        final on = v.text.trim().isNotEmpty, bg = on ? C.bordeaux : const Color(0xffd9d4d1);
        return AnimatedScale(scale: on ? 1 : .88, duration: const Duration(milliseconds: 260), curve: molla, child: Tondo(L.send, label: label, s: 46, bg: bg, bordo: bg, fg: on ? Colors.white : C.testo, onTap: on ? () => onTap(c.text) : null));
      });
}

class ChipX extends StatelessWidget {
  final String text;
  final bool on, pieno, tendina;
  final VoidCallback? onTap;
  final IconData? icon;
  final double h;
  const ChipX(this.text, {super.key, this.tendina = false, this.on = false, this.pieno = false, this.onTap, this.icon, this.h = 32});
  @override
  Widget build(BuildContext context) {
    final fg = on && pieno ? const Color(0xfffff8ef) : C.scuro;
    return Tap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        height: h,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: on ? (pieno ? C.bordeaux : C.giallo) : const Color(0xfffffefc), borderRadius: BorderRadius.circular(h / 2), border: Border.all(color: on ? (pieno ? C.bordeaux : C.scuro) : C.scuro.withValues(alpha: .35))),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: on && pieno ? fg : C.bordeaux), const SizedBox(width: 6)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, 600, fg))),
          if (tendina) ...[const SizedBox(width: 6), Icon(L.chevronDown, size: 16, color: on && pieno ? fg : C.bordeaux)],
        ]),
      ),
    );
  }
}

/// Raised cream card used across the whole app.
class Carta extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final VoidCallback? onTap;
  final bool on;
  final double r;
  final Color bg;
  const Carta({super.key, required this.child, this.pad = const EdgeInsets.all(16), this.onTap, this.on = false, this.r = 24, this.bg = const Color(0xfffcf7ef)});
  @override
  Widget build(BuildContext context) {
    final b = AnimatedContainer(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, padding: pad, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(r), border: Border.all(color: on ? C.bordeaux : C.bordo.withValues(alpha: .7), width: on ? 2 : 1), boxShadow: _shadow), child: child);
    return onTap == null ? b : Tap(onTap: onTap, scala: .975, child: b);
  }
}

/// Choice tile from the setup screens: selected = solid bordeaux with cream content.
class Scelta extends StatelessWidget {
  final String text;
  final IconData? icon;
  final bool on;
  final VoidCallback onTap;
  final double h;
  const Scelta(this.text, {super.key, this.icon, required this.on, required this.onTap, this.h = 64});
  @override
  Widget build(BuildContext context) {
    final fg = on ? C.crema : C.scuro;
    return Semantics(
      selected: on,
      child: Tap(
        label: text,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          height: h,
          padding: EdgeInsets.symmetric(horizontal: icon == null ? 4 : 18),
          decoration: BoxDecoration(color: on ? C.bordeaux : C.crema, borderRadius: BorderRadius.circular(h == 64 ? 24 : h / 2), border: Border.all(color: on ? C.bordeaux : C.scuro.withValues(alpha: .22))),
          child: icon == null
              ? Center(child: Text(text, style: t(14, 500, fg)))
              : Row(children: [Icon(icon, size: 22, color: on ? C.crema : C.bordeaux), const SizedBox(width: 13), Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, 500, fg)))]),
        ),
      ),
    );
  }
}

/// Picture tile: selected = 2 px bordeaux outline and a round check in the corner.
class SceltaCard extends StatelessWidget {
  final Widget child;
  final bool on;
  final VoidCallback onTap;
  final double? h;
  final String label;
  final EdgeInsets pad;
  const SceltaCard({super.key, required this.child, required this.on, required this.onTap, required this.label, this.h, this.pad = EdgeInsets.zero});
  @override
  Widget build(BuildContext context) => Semantics(
        selected: on,
        child: Tap(
          label: label,
          onTap: onTap,
          child: Stack(children: [
            Container(height: h, width: double.infinity, padding: pad, decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.scuro.withValues(alpha: .22))), child: child),
            Positioned.fill(child: IgnorePointer(child: AnimatedOpacity(opacity: on ? 1 : 0, duration: const Duration(milliseconds: 200), child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: C.bordeaux, width: 2)))))),
            Positioned(right: 9, top: 9, child: AnimatedScale(scale: on ? 1 : 0, duration: const Duration(milliseconds: 380), curve: molla, child: Container(width: 24, height: 24, decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle), child: const Icon(L.check, size: 15, color: C.crema)))),
          ]),
        ),
      );
}

/// 51×31 switch from the prototype.
class Interruttore extends StatelessWidget {
  final bool on;
  const Interruttore(this.on, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          width: 51,
          height: 31,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: on ? C.bordeaux : const Color(0xffd9c9bd), borderRadius: BorderRadius.circular(16)),
          child: AnimatedAlign(duration: const Duration(milliseconds: 420), curve: molla, alignment: on ? Alignment.centerRight : Alignment.centerLeft, child: Container(width: 25, height: 25, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2))]))),
        ),
      );
}

class Spunta extends StatelessWidget {
  final bool on;
  final double s;
  const Spunta(this.on, {super.key, this.s = 26});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: s,
        height: s,
        decoration: BoxDecoration(color: on ? C.bordeaux : Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.bordeaux, width: 1.2)),
        child: AnimatedScale(scale: on ? 1 : 0, duration: const Duration(milliseconds: 380), curve: molla, child: Icon(L.check, size: s * .62, color: Colors.white)),
      );
}

class Campo extends StatelessWidget {
  final TextEditingController c;
  final String hint;
  final IconData? icon;
  final bool pwd, invio;
  final Widget? coda;
  final ValueChanged<String>? onChanged, onSubmit;
  final TextInputType? tipo;
  final double h;
  final Iterable<String>? auto;
  const Campo(this.c, this.hint, {super.key, this.icon, this.pwd = false, this.coda, this.onChanged, this.onSubmit, this.tipo, this.h = 50, this.auto, this.invio = false});
  @override
  Widget build(BuildContext context) => Container(
        height: h,
        padding: EdgeInsets.only(left: 17, right: coda is Invio ? 4 : 17),
        decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(h / 2), border: Border.all(color: C.bordo)),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: C.bordeaux), const SizedBox(width: 11)],
          Expanded(child: TextField(controller: c, obscureText: pwd, onChanged: onChanged, onSubmitted: onSubmit, keyboardType: tipo, autofillHints: auto, textInputAction: invio ? TextInputAction.send : null, cursorColor: C.bordeaux, style: t(14), decoration: InputDecoration.collapsed(hintText: hint, hintStyle: t(14, 400, C.testo.withValues(alpha: .8))))),
          ?coda,
        ]),
      );
}

/// The wardrobe's search field, shared by every page where a garment has to be found.
Widget campoCerca(TextEditingController q, VoidCallback su, {double h = 50}) => Campo(q, 'Cerca un capo, colore, stagione, casa…', h: h, icon: L.search, onChanged: (_) => su(), coda: q.text.isEmpty ? null : Tap(label: 'Cancella ricerca', onTap: () {
      q.clear();
      su();
    }, child: const Icon(L.x, size: 18, color: C.bordeaux)));

Widget etichetta(String s) => Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 7), child: Text(s, style: t(11.5, 500, C.testo)));

// ---------- garments
final Map<String, Uint8List> foto = {};
Uint8List dataUrl(String s) => base64Decode(s.substring(s.indexOf(',') + 1));
bool fotoLette = false; // the stored photos have been read: only now a garment without its photo has really lost it

/// Adds the stored photos: a broken one is skipped, one taken in the meantime stays.
void leggiFoto(String s) {
  for (final e in (jsonDecode(s) as Map).entries) {
    try {
      final b = dataUrl(e.value);
      if (b.isNotEmpty) foto.putIfAbsent(e.key, () => b);
    } catch (_) {}
  }
}

bool haImmagine(Capo c) => !c.foto || foto[c.id] != null;

/// The same picture as [CapoImg], for the browser side.
String srcCapo(Capo c) => foto[c.id] != null ? 'data:image/webp;base64,${base64Encode(foto[c.id]!)}' : 'assets/assets/capi/${c.id.startsWith('u_') ? c.id.substring(2) : c.id}.webp';

class CapoImg extends StatelessWidget {
  final Capo c;
  final Alignment al;
  const CapoImg(this.c, {super.key, this.al = Alignment.center});
  @override
  Widget build(BuildContext context) {
    final b = foto[c.id];
    if (b != null) return Image.memory(b, fit: BoxFit.contain, alignment: al, gaplessPlayback: true, filterQuality: FilterQuality.medium);
    if (c.foto) return const Icon(L.shirt, color: C.bordo);
    return Image.asset('assets/capi/${c.id.startsWith('u_') ? c.id.substring(2) : c.id}.webp', fit: BoxFit.contain, alignment: al, filterQuality: FilterQuality.medium);
  }
}

/// Preset photo, or a flat lay composed from the real garments.
class OutfitView extends StatelessWidget {
  final Outfit o;
  final List<Capo>? capi; // garments that are not in the wardrobe
  const OutfitView(this.o, {super.key, this.capi});
  static const _pos = {
    'fs': {'sopra': [.47, .05, .5, .37], 'fuori': [.0, .0, .66, .46]},
    's': {'sopra': [.15, .0, .7, .44]},
  };
  @override
  Widget build(BuildContext context) {
    if (o.immagine != null) return Image.asset('assets/outfit/${o.immagine}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    final m = {for (final c in capi ?? app.pezzi(o)) c.slot: c};
    final f = m.containsKey('fuori'), a = m.containsKey('abito');
    final p = <String, List<double>>{
      if (a) 'abito': f ? [.4, .02, .58, .8] : [.17, .0, .66, .82],
      'sotto': [.2, .4, .58, .6],
      ..._pos[f && !a ? 'fs' : 's']!,
      if (f && a) 'fuori': [.0, .02, .58, .48],
      if (f && !m.containsKey('sopra')) 'fuori': [.12, .0, .76, .47],
      'scarpe': a ? [.33, .84, .34, .16] : [.66, .84, .34, .15],
      'testa': [.74, .42, .26, .15],
      'borsa': [.0, .62, .27, .22],
    };
    return AspectRatio(
      aspectRatio: .66,
      child: LayoutBuilder(
        builder: (_, k) => Stack(clipBehavior: Clip.none, children: [
          for (final s in ['sotto', 'abito', 'sopra', 'fuori', 'scarpe', 'testa', 'borsa'])
            if (m[s] != null) Positioned(left: p[s]![0] * k.maxWidth, top: p[s]![1] * k.maxHeight, width: p[s]![2] * k.maxWidth, height: p[s]![3] * k.maxHeight, child: CapoImg(m[s]!, al: s == 'sotto' ? Alignment.topCenter : Alignment.center)),
        ]),
      ),
    );
  }
}

class CapoCard extends StatelessWidget {
  final Capo c;
  final bool on, box, nome;
  final VoidCallback? onTap;
  final double w, h;
  const CapoCard(this.c, {super.key, this.on = false, this.box = false, this.nome = true, this.onTap, this.w = 104, this.h = 126});
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        label: c.nome,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          width: w,
          height: h,
          decoration: BoxDecoration(color: const Color(0xfffcf7ef), borderRadius: BorderRadius.circular(22), border: Border.all(color: on ? C.bordeaux : C.linea, width: on ? 2 : 1), boxShadow: _shadow),
          child: Stack(children: [
            Padding(padding: EdgeInsets.fromLTRB(10, 10, 10, nome ? 26 : 10), child: Center(child: CapoImg(c))),
            if (nome) Positioned(left: 6, right: 6, bottom: 8, child: Text(c.nome, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(10.5, 500))),
            if (box) Positioned(right: 6, top: 6, child: AnimatedScale(scale: on ? 1 : 0, duration: const Duration(milliseconds: 360), curve: molla, child: const Spunta(true, s: 20))),
          ]),
        ),
      );
}

// ---------- brand
final Path blobPath = Path()
  ..moveTo(254.09, 254.68)..cubicTo(281.96, 300.76, 220.94, 398.73, 152.31, 382.12)..cubicTo(83.68, 365.51, 54.86, 358.14, 12.45, 307.46)..cubicTo(-29.95, 256.78, 51.93, 123.37, 23.05, 92.18)..cubicTo(-5.83, 60.99, 8.98, -22.47, 80.95, 5.72)..cubicTo(152.91, 33.92, 183.48, 19.99, 229.47, 56.18)..cubicTo(275.47, 92.37, 226.22, 208.61, 254.09, 254.68)..close();

class BlobPainter extends CustomPainter {
  const BlobPainter();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 261, s.height / 384);
    c.drawPath(blobPath, Paint()..color = C.crema);
    c.restore();
  }

  @override
  bool shouldRepaint(BlobPainter o) => false;
}

class Logo extends StatelessWidget {
  final double w;
  const Logo({super.key, this.w = 142});
  @override
  Widget build(BuildContext context) => Image.asset('assets/img/logo.png', width: w, semanticLabel: 'Relook', filterQuality: FilterQuality.medium);
}

class _P extends CustomPainter {
  final Path p;
  final Color c;
  final Size da;
  final double stroke;
  const _P(this.p, this.c, this.da, this.stroke);
  @override
  void paint(Canvas k, Size s) {
    k.scale(s.width / da.width, s.height / da.height);
    k.drawPath(p, Paint()..color = c..style = stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill..strokeWidth = stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_P o) => o.c != c;
}

final Path _persona = Path()
  ..fillType = PathFillType.evenOdd
  ..addOval(const Rect.fromLTWH(0, 0, 32.53, 32.97))
  ..addOval(const Rect.fromLTWH(10.75, 7.03, 11.02, 12.2))
  ..addPath((Path()..moveTo(6.17, 26.54)..cubicTo(8.61, 29.18, 12.36, 30.86, 16.26, 30.86)..cubicTo(20.14, 30.86, 23.9, 29.18, 26.35, 26.54)..cubicTo(24.58, 23.69, 20.65, 22, 16.26, 22)..cubicTo(11.82, 22, 7.91, 23.72, 6.17, 26.54)..close()), Offset.zero);
final Path _oggi = Path()
  ..fillType = PathFillType.evenOdd
  ..addRRect(RRect.fromLTRBR(0, 0, 16.7, 22, const Radius.circular(3)))
  ..addRRect(RRect.fromLTRBR(3.06, 9.83, 13.64, 18.82, const Radius.circular(1.3)))
  ..addRRect(RRect.fromLTRBR(3.69, 6.83, 9.94, 7.96, const Radius.circular(.56)))
  ..addRRect(RRect.fromLTRBR(3.69, 3.8, 13.31, 4.95, const Radius.circular(.56)));
final Path _gruccia = Path()
  ..moveTo(9.6, 5.2)..cubicTo(9.6, 2.9, 11, 1.5, 12.9, 1.5)..cubicTo(14.8, 1.5, 16.2, 2.9, 16.2, 4.7)..cubicTo(16.2, 6.6, 14.9, 7.3, 13.8, 8)..cubicTo(13.2, 8.4, 13, 8.9, 13, 9.7)
  ..lineTo(23.6, 16.7)..cubicTo(25.2, 17.8, 24.5, 20.3, 22.6, 20.3)..lineTo(3.4, 20.3)..cubicTo(1.5, 20.3, .8, 17.8, 2.4, 16.7)..lineTo(13, 9.7);

Widget iconaPersona(double s) => CustomPaint(size: Size(s, s), painter: _P(_persona, C.bordeaux, const Size(32.5, 33), 0));
Widget iconaOggi(Color c) => CustomPaint(size: const Size(16.7, 22), painter: _P(_oggi, c, const Size(16.7, 22), 0));
Widget iconaGruccia(Color c) => CustomPaint(size: const Size(26, 22), painter: _P(_gruccia, c, const Size(26, 22), 1.6));

// ---------- page frame: status bar area, back/logo and profile stay pinned while the body scrolls
class Pagina extends StatelessWidget {
  final String? titolo, sotto;
  final bool logo, profilo, indietro_, bar, scroll;
  final List<Widget> children;
  final Widget? body, fondo, azione;
  final VoidCallback? onBack;
  final double lato;
  const Pagina({super.key, this.titolo, this.sotto, this.logo = false, this.profilo = true, this.indietro_ = true, this.bar = true, this.children = const [], this.body, this.fondo, this.onBack, this.azione, this.scroll = true, this.lato = 20});
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context), kb = mq.viewInsets.bottom;
    final under = (bar ? 84.0 : 20.0) + mq.padding.bottom;
    final aSinistra = titolo != null && !logo && !indietro_, titoloStile = t(27, 700).copyWith(height: 1.12); // main tabs: title in the header, next to bell and profile
    final testa = Padding(
      padding: EdgeInsets.fromLTRB(18, mq.padding.top + 8, 24, 0),
      child: SizedBox(
        height: 38,
        child: Row(children: [
          if (logo) const Padding(padding: EdgeInsets.only(left: 10), child: Logo()) else if (indietro_) Tap(scala: .86, label: 'Indietro', onTap: onBack ?? () => indietro(), child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: C.bg, border: Border.all(color: C.scuro)), child: const Icon(L.arrowLeft, size: 19, color: C.scuro))),
          if (aSinistra) Expanded(child: Padding(padding: const EdgeInsets.only(left: 2), child: Semantics(header: true, child: Text(titolo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: titoloStile)))) else const Spacer(),
          ?azione,
          if ((logo || !indietro_) && profilo && bar) Padding(padding: const EdgeInsets.only(right: 10), child: _campanella()),
          if (profilo) Tap(scala: .88, label: 'Profilo', onTap: () => apriProfilo(), child: iconaPersona(33)),
        ]),
      ),
    );
    final list = [
      if (titolo != null && !aSinistra) Padding(padding: const EdgeInsets.only(top: 14), child: Text(titolo!, textAlign: TextAlign.center, style: titoloStile)),
      if (sotto != null) Padding(padding: const EdgeInsets.fromLTRB(10, 6, 10, 0), child: Text(sotto!, textAlign: TextAlign.center, style: t(13, 400, C.testo))),
      if (titolo != null && !aSinistra) const SizedBox(height: 16),
      ...children,
    ];
    return Material(
      color: C.bg,
      child: ListenableBuilder(
        listenable: app,
        builder: (_, _) => Column(children: [
          testa,
          Expanded(
            child: body ??
                ListView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(lato, 0, lato, fondo == null ? under + kb + 12 : 14),
                  children: list,
                ),
          ),
          if (fondo != null) Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, kb > 0 ? kb + 10 : under), child: fondo),
        ]),
      ),
    );
  }
}

late VoidCallback apriProfilo, apriNotifiche;

/// Bell next to the profile, with how many notices are still unread.
Widget _campanella() {
  final n = app.nuove.length;
  return Tap(
    scala: .88,
    label: n == 0 ? 'Notifiche' : 'Notifiche, $n da leggere',
    onTap: () => apriNotifiche(),
    child: SizedBox(
      width: 38,
      height: 38,
      child: Stack(alignment: Alignment.center, children: [
        const Icon(L.bell, size: 25, color: C.bordeaux),
        if (n > 0) Positioned(right: 1, top: 1, child: Container(width: 17, height: 17, alignment: Alignment.center, decoration: BoxDecoration(color: C.bordeaux, shape: BoxShape.circle, border: Border.all(color: C.bg, width: 1.5)), child: Text('$n', textScaler: TextScaler.noScaling, style: t(9.5, 700, C.crema).copyWith(height: 1)))),
      ]),
    ),
  );
}

// ---------- toast with real undo
class Avviso {
  final String text;
  final IconData icon;
  final VoidCallback? undo;
  Avviso(this.text, this.icon, this.undo);
}

final avviso = ValueNotifier<Avviso?>(null);
void toast(String s, {VoidCallback? undo, IconData icon = L.circleCheck}) {
  final a = Avviso(s, icon, undo);
  avviso.value = a;
  Future.delayed(const Duration(milliseconds: 4200), () => identical(avviso.value, a) ? avviso.value = null : null);
}

class AvvisoView extends StatelessWidget {
  final double bottom;
  const AvvisoView({super.key, required this.bottom});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: avviso,
        builder: (_, a, _) => AnimatedPositioned(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          left: 20,
          right: 20,
          bottom: bottom,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 620),
            reverseDuration: const Duration(milliseconds: 220),
            transitionBuilder: (c, an) => FadeTransition(opacity: CurvedAnimation(parent: an, curve: const Interval(0, .5)), child: SlideTransition(position: Tween(begin: const Offset(0, .7), end: Offset.zero).animate(CurvedAnimation(parent: an, curve: molla, reverseCurve: Curves.easeIn)), child: c)),
            child: a == null
                ? const SizedBox(width: double.infinity)
                : Material(
                    key: ObjectKey(a),
                    color: Colors.transparent,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.fromLTRB(15, 9, 6, 9),
                      decoration: BoxDecoration(color: C.teal, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 6))]),
                      child: Row(children: [
                        Icon(a.icon, size: 18, color: Colors.white),
                        const SizedBox(width: 10),
                        Expanded(child: Text(a.text, style: t(12.5, 500, Colors.white))),
                        if (a.undo != null)
                          Tap(
                            onTap: () {
                              a.undo!();
                              avviso.value = null;
                            },
                            child: Padding(padding: const EdgeInsets.all(10), child: Text('Annulla', style: t(13, 700, Colors.white).copyWith(decoration: TextDecoration.underline, decorationColor: Colors.white))),
                          )
                        else
                          const SizedBox(width: 8),
                      ]),
                    ),
                  ),
          ),
        ),
      );
}

// ---------- modals
/// Where a widget is on the app's own canvas, to open a menu from it.
Rect posto(BuildContext c) {
  final b = c.findRenderObject() as RenderBox, n = nav.currentContext!.findRenderObject();
  return Rect.fromPoints(b.localToGlobal(Offset.zero, ancestor: n), b.localToGlobal(b.size.bottomRight(Offset.zero), ancestor: n));
}

/// Unrolls a menu out of the button above it: a clip that starts as wide as the button and grows to the whole panel.
class _Tendina extends CustomClipper<RRect> {
  final Animation<double> a;
  final double x, w;
  _Tendina(this.a, this.x, this.w) : super(reclip: a);
  @override
  RRect getClip(Size s) => RRect.lerp(RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, w, 0), const Radius.circular(18)), RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(30)), a.value)!;
  @override
  bool shouldReclip(_Tendina o) => o.x != x || o.w != w;
}

/// Comes up from the bottom; [centro] pops in the middle, [da] drops down from the button at that place.
Future<R?> foglio<R>(WidgetBuilder b, {bool centro = false, Rect? da}) => nav.currentState!.push(PageRouteBuilder<R>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Chiudi',
      barrierColor: Color(da == null ? 0x73200c12 : 0x40200c12),
      settings: const RouteSettings(name: 'modal'),
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: Duration(milliseconds: centro ? 140 : 240),
      pageBuilder: (c, a, _) {
        final mq = MediaQuery.of(c);
        // With the keyboard open there is no room under the button: the menu moves up.
        final su = da == null ? 0.0 : mq.viewInsets.bottom > 0 ? mq.padding.top + 10 : da.bottom + 8;
        final box = ConstrainedBox(constraints: BoxConstraints(maxHeight: mq.size.height - (da == null ? mq.padding.top + 40 : su + 14) - mq.viewInsets.bottom), child: Material(color: C.bg, clipBehavior: Clip.antiAlias, borderRadius: BorderRadius.circular(30), child: ListenableBuilder(listenable: app, builder: (_, _) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 22, 22, 22), child: b(c)))));
        final p = EdgeInsets.fromLTRB(16, 0, 16, max(mq.viewInsets.bottom, mq.padding.bottom) + 14);
        if (da != null) {
          final m = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
          return AnimatedPadding(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.fromLTRB(16, su, 16, 0),
            child: Align(
              alignment: Alignment.topCenter,
              child: ClipRRect(
                clipper: _Tendina(m, da.left - 16, da.width),
                child: Stack(children: [
                  box,
                  // Starts in the colour of the button.
                  Positioned.fill(child: IgnorePointer(child: FadeTransition(opacity: ReverseAnimation(CurvedAnimation(parent: a, curve: const Interval(0, .6))), child: const ColoredBox(color: C.giallo)))),
                ]),
              ),
            ),
          );
        }
        if (centro) return Padding(padding: p, child: Center(child: box));
        return Padding(padding: p, child: Align(alignment: Alignment.bottomCenter, child: _Trascina(child: box)));
      },
      transitionsBuilder: (_, a, _, w) {
        if (da != null) return w; // it animates itself
        final m = CurvedAnimation(parent: a, curve: const Molla(.86), reverseCurve: Curves.easeInCubic);
        return centro ? FadeTransition(opacity: CurvedAnimation(parent: a, curve: const Interval(0, .4), reverseCurve: const Interval(0, .55, curve: Curves.easeOut)), child: ScaleTransition(scale: Tween(begin: .88, end: 1.0).animate(m), child: w)) : SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(m), child: w);
      },
    ));

/// Drag down to dismiss, springs back otherwise.
class _Trascina extends StatefulWidget {
  final Widget child;
  const _Trascina({required this.child});
  @override
  State<_Trascina> createState() => _TrascinaState();
}

class _TrascinaState extends State<_Trascina> with SingleTickerProviderStateMixin {
  late final a = AnimationController.unbounded(vsync: this, value: 0);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onVerticalDragUpdate: (d) => a.value = max(-14, a.value + d.delta.dy * (a.value < 0 ? .25 : 1)),
        onVerticalDragEnd: (d) => a.value > 110 || d.velocity.pixelsPerSecond.dy > 700 ? Navigator.pop(context) : a.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 320, damping: 24), a.value, 0, d.velocity.pixelsPerSecond.dy)),
        child: AnimatedBuilder(animation: a, child: widget.child, builder: (_, c) => Transform.translate(offset: Offset(0, a.value), child: c)),
      );
}

Future<bool> conferma(String tit, String txt, String si, {String no = 'Annulla'}) async {
  var chiuso = false;
  void esci(BuildContext c, bool v) {
    if (chiuso) return;
    chiuso = true;
    Navigator.pop(c, v);
  }
  return await foglio<bool>(centro: true, (c) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tit, textAlign: TextAlign.center, style: t(20, 700)),
        const SizedBox(height: 8),
        Text(txt, textAlign: TextAlign.center, style: t(14, 400, C.testo)),
        const SizedBox(height: 20),
        Btn(si, onTap: () => esci(c, true)),
        const SizedBox(height: 10),
        Btn(no, tono: Tono.vuoto, onTap: () => esci(c, false)),
      ])) ??
      false;
}

Future<String?> chiedi(String tit, String hint, {String iniziale = '', String ok = 'Conferma', IconData? icon}) {
  final k = TextEditingController(text: iniziale);
  return foglio<String>((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tit, textAlign: TextAlign.center, style: t(20, 700)),
        const SizedBox(height: 16),
        Campo(k, hint, icon: icon, onSubmit: (v) => Navigator.pop(c, v.trim())),
        const SizedBox(height: 14),
        Btn(ok, onTap: () => Navigator.pop(c, k.text.trim())),
      ]));
}

Future<String?> scegli(String tit, List<String> voci, {String? ora}) => foglio<String>((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tit, textAlign: TextAlign.center, style: t(20, 700)),
      const SizedBox(height: 14),
      for (final v in voci)
        Tap(onTap: () => Navigator.pop(c, v), child: Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 16), margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: v == ora ? C.giallo : C.crema, borderRadius: BorderRadius.circular(24)), child: Row(children: [Expanded(child: Text(v, style: t(14, 600))), if (v == ora) const Icon(L.check, size: 18, color: C.bordeaux)]))),
    ]));

/// Green tick page used for every "done" moment.
class Fatto extends StatelessWidget {
  final String titolo_, testo;
  final Widget? img;
  final List<Widget> azioni;
  final VoidCallback? undo;
  const Fatto(this.titolo_, this.testo, {super.key, this.img, this.azioni = const [], this.undo});
  @override
  Widget build(BuildContext context) => Pagina(
        logo: true,
        fondo: Column(children: [for (final (i, a) in azioni.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 10), child: In(i: 6 + i, child: a))]),
        children: [
          const SizedBox(height: 26),
          const Center(child: Festa()),
          const SizedBox(height: 24),
          In(i: 2, child: Text(titolo_, textAlign: TextAlign.center, style: titolo)),
          if (undo != null) Center(child: Tap(onTap: undo, child: Padding(padding: const EdgeInsets.all(8), child: Text('Annulla', style: t(13, 700).copyWith(decoration: TextDecoration.underline))))),
          In(i: 3, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: Text(testo, textAlign: TextAlign.center, style: t(14, 400, C.testo)))),
          if (img != null) In(i: 4, da: .8, child: Center(child: Container(margin: const EdgeInsets.only(top: 18), width: 130, height: 180, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.linea), boxShadow: ombra), child: img))),
        ],
      );
}

class Festa extends StatefulWidget {
  const Festa({super.key});
  @override
  State<Festa> createState() => _FestaState();
}

class _FestaState extends State<Festa> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..forward();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(width: 200, height: 110, child: AnimatedBuilder(animation: a, builder: (_, _) => CustomPaint(painter: _FestaP(a.value))));
}

class _FestaP extends CustomPainter {
  final double v;
  _FestaP(this.v);
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), k = molla.transform((v / .6).clamp(0, 1)), e = Curves.easeOutCubic.transform(((v - .12) / .88).clamp(0, 1));
    const col = [C.bordeaux, C.giallo, Color(0xffd98ba0), C.teal, C.bordo];
    if (e < 1) {
      for (var i = 0; i < 14; i++) {
        final an = i / 14 * 2 * pi + .2, d = 38 + e * (34 + i % 3 * 14);
        c.save();
        c.translate(o.dx + cos(an) * d * 1.25, o.dy + sin(an) * d + e * e * 14);
        c.rotate(an + e * 3);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 8, height: 3.2), const Radius.circular(1.6)), Paint()..color = col[i % 5].withValues(alpha: 1 - e));
        c.restore();
      }
    }
    c.drawCircle(o, 40 * k, Paint()..color = const Color(0xff1f5c55));
    final p = Path()..moveTo(o.dx - 14, o.dy + 1)..lineTo(o.dx - 4, o.dy + 11)..lineTo(o.dx + 15, o.dy - 10);
    final m = p.computeMetrics().first;
    c.drawPath(m.extractPath(0, m.length * Curves.easeOutCubic.transform(((v - .22) / .3).clamp(0, 1))), Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_FestaP o) => o.v != v;
}

/// Liquid glass, for the tab bar and the + menu. Real phones get a solid tint: blurring the page under it on every frame is what made them stutter.
class Vetro extends StatelessWidget {
  final Widget child;
  final double r;
  final Color tinta;
  const Vetro({super.key, required this.child, this.r = 29, this.tinta = const Color(0xc4fffdf9)});
  @override
  Widget build(BuildContext context) {
    final b = DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(r), border: Border.all(color: Colors.white.withValues(alpha: .85)), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: sim ? [Colors.white.withValues(alpha: .82), tinta] : [Colors.white, tinta.withValues(alpha: .97)])), child: child);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(r), boxShadow: const [BoxShadow(color: Color(0x2e450d1d), blurRadius: 14, offset: Offset(0, 5))]),
      child: ClipRRect(borderRadius: BorderRadius.circular(r), child: sim ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: b) : b),
    );
  }
}
