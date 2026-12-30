import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'crea.dart';
import 'data.dart';
import 'guardaroba.dart';
import 'ia.dart';
import 'icons.dart';
import 'js.dart';
import 'main.dart';
import 'ui.dart';

int _n = 0;

/// Live viewfinder. Falls back to the system camera / gallery when permission is missing.
class Mirino extends StatefulWidget {
  final ValueChanged<String> onFoto;
  final bool frontale, ovale;
  final Widget? coda;
  const Mirino({super.key, required this.onFoto, this.frontale = false, this.ovale = false, this.coda});
  @override
  State<Mirino> createState() => _MirinoState();
}

class _MirinoState extends State<Mirino> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final id = 'cam${_n++}';
  late bool front = widget.frontale;
  late final lampo = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  String stato = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _via());
    if (!widget.frontale) js('warm').ignore(); // models load while the user frames the garment
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // iOS ends the track in background: reopen on return.
    if (s == AppLifecycleState.resumed && ModalRoute.of(context)?.isCurrent == true) _via();
  }

  Future<void> _via() async {
    for (var i = 0; i < 75; i++) {
      final r = await js('cam', [id, front ? 'user' : 'environment']).catchError((_) => 'error');
      if (!mounted) return js('stop').ignore();
      if (r != 'novideo') return setState(() => stato = r);
      await Future.delayed(const Duration(milliseconds: 80));
    }
    if (mounted) setState(() => stato = 'error');
  }

  @override
  void dispose() {
    js('stop').ignore();
    WidgetsBinding.instance.removeObserver(this);
    lampo.dispose();
    super.dispose();
  }

  Future<void> _scatta() async {
    if (stato != 'ok') return _scegli(true);
    lampo.forward(from: 0);
    final s = await js('snap', [id]);
    if (!mounted) return;
    s.isEmpty ? toast('La fotocamera non è ancora pronta', icon: L.camera) : widget.onFoto(s);
  }

  Future<void> _scegli([bool cam = false]) async {
    final s = await js('pick', [cam]);
    if (s.isNotEmpty && mounted) widget.onFoto(s);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(44),
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/img/muro.webp', fit: BoxFit.cover),
                dom('video', id),
                if (stato != 'ok')
                  ColoredBox(
                    color: const Color(0x99200c12),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(34),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(stato.isEmpty ? L.aperture : L.camera, size: 38, color: Colors.white),
                          const SizedBox(height: 12),
                          Text(stato.isEmpty ? 'Apro la fotocamera…' : stato == 'NotAllowedError' ? 'Permesso negato. Consenti la fotocamera nelle impostazioni del browser, oppure scegli una foto.' : 'Fotocamera non disponibile. Puoi scegliere una foto.', textAlign: TextAlign.center, style: t(14, 500, Colors.white)),
                          if (stato.isNotEmpty) ...[const SizedBox(height: 16), SizedBox(width: 190, child: Btn('Riprova', tono: Tono.chiaro, h: 42, onTap: _via))],
                        ]),
                      ),
                    ),
                  ),
                CustomPaint(painter: _Angoli(widget.ovale)),
                FadeTransition(opacity: ReverseAnimation(CurvedAnimation(parent: lampo, curve: Curves.easeOut)), child: const IgnorePointer(child: ColoredBox(color: Colors.white))),
                Positioned(
                  right: 18,
                  top: 18,
                  child: Tondo(L.switchCamera, label: 'Cambia fotocamera', s: 44, bg: const Color(0xccfffcf7), onTap: () {
                    front = !front;
                    _via();
                  }),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          VoceCamera(L.images, 'Galleria', _scegli),
          Tap(
            scala: .86,
            label: 'Scatta',
            onTap: _scatta,
            child: Container(width: 76, height: 76, padding: const EdgeInsets.all(5), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.bordeaux, width: 3)), child: const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: C.bordeaux), child: Icon(L.camera, color: Colors.white, size: 26))),
          ),
          widget.coda ?? const SizedBox(width: 92),
        ]),
      ]);
}

/// A round camera action with its name underneath.
class VoceCamera extends StatelessWidget {
  final IconData icon;
  final String nome;
  final VoidCallback onTap;
  const VoceCamera(this.icon, this.nome, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 92,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Tondo(icon, label: nome, s: 52, onTap: onTap),
          const SizedBox(height: 4),
          ExcludeSemantics(child: Text(nome, textAlign: TextAlign.center, style: t(11.5, 600))),
        ]),
      );
}

class _Angoli extends CustomPainter {
  final bool ovale;
  _Angoli(this.ovale);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    if (ovale) {
      final r = Rect.fromCenter(center: Offset(s.width / 2, s.height * .47), width: s.width * .6, height: s.height * .62);
      c.drawPath(Path()..fillType = PathFillType.evenOdd..addRect(Offset.zero & s)..addOval(r), Paint()..color = const Color(0x77200c12));
      c.drawOval(r, p);
      return;
    }
    const k = 34.0, m = 30.0, r = 18.0;
    for (final (x, y) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      c.save();
      c.translate(x == 0 ? m : s.width - m, y == 0 ? m : s.height - m);
      c.scale(x == 0 ? 1 : -1, y == 0 ? 1 : -1);
      c.drawPath(Path()..moveTo(0, k)..lineTo(0, r)..quadraticBezierTo(0, 0, r, 0)..lineTo(k, 0), p);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Angoli o) => false;
}

/// Camera page with title, reused by wardrobe, shopping, setup and colour analysis.
class PaginaCamera extends StatelessWidget {
  final String tit, sotto;
  final ValueChanged<String> onFoto;
  final bool frontale, ovale;
  final Widget? coda, sopra;
  const PaginaCamera(this.tit, this.sotto, {super.key, required this.onFoto, this.frontale = false, this.ovale = false, this.coda, this.sopra});
  @override
  Widget build(BuildContext context) => Pagina(
        bar: false,
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(28, 12, 28, 4), child: Text(tit, textAlign: TextAlign.center, style: t(22, 700).copyWith(height: 1.15))),
          Padding(padding: const EdgeInsets.fromLTRB(34, 0, 34, 12), child: Text(sotto, textAlign: TextAlign.center, style: t(13, 400, C.testo))),
          ?sopra,
          Expanded(child: Mirino(onFoto: onFoto, frontale: frontale, ovale: ovale, coda: coda)),
          SizedBox(height: 22 + MediaQuery.of(context).padding.bottom),
        ]),
      );
}

class Aggiungi extends StatefulWidget {
  const Aggiungi({super.key});
  @override
  State<Aggiungi> createState() => _AggiungiState();
}

class _AggiungiState extends State<Aggiungi> {
  bool multi = false;
  @override
  Widget build(BuildContext context) => PaginaCamera(
        'Aggiungi al tuo guardaroba',
        multi ? 'Stendi i capi ben separati, senza sovrapporli.' : 'Inquadra il capo intero: riconosciamo categoria, colore e stagione.',
        sopra: quanti(multi, (v) => setState(() => multi = v)),
        onFoto: (s) => go(multi ? Riconosco(s, multi: true, onFatto: aggiuntiTutti) : Riconosco(s), bar: false, replace: true),
        coda: const VoceCamera(L.link, 'Incolla un link', incollaLink),
      );
}

Widget quanti(bool multi, ValueChanged<bool> su) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final (v, n) in const [(false, 'Uno alla volta'), (true, 'Tanti insieme')]) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChipX(n, pieno: true, on: multi == v, onTap: () => su(v)))]));

VoidCallback salvaCapi(List<(Capo, String)> l) {
  for (final (c, img) in l) {
    salvaFoto(c, img).ignore();
  }
  return app.act(() => app.capi.insertAll(0, [for (final x in l) x.$1]));
}

void aggiuntiTutti(List<(Capo, String)> l) {
  final u = salvaCapi(l);
  vaiTab(1);
  toast(l.length == 1 ? '1 capo aggiunto' : '${l.length} capi aggiunti', undo: u);
}

void _riconosci(String s) => go(Riconosco(s), bar: false);

Future<void> daGalleria([ValueChanged<String> su = _riconosci]) async {
  final s = await js('pick', [false]);
  if (s.isNotEmpty) su(s);
}

/// New photo for a garment that lost its own: only the picture changes, the garment keeps its details and history.
void rimettiFoto(Capo c) => daGalleria((s) => go(Riconosco(s, onFatto: (l) {
      salvaFoto(c, l.first.$2).ignore();
      app.save();
      indietro();
    }), bar: false));

/// The https link in a pasted text: apps often share "Guarda questo capo https://…", and people type "www.…".
String? linkDa(String s) {
  final m = RegExp(r'(https?://)?((?:[a-z0-9-]+\.)+[a-z]{2,}(?:[/?#]\S*)?)', caseSensitive: false).allMatches(s), v = m.where((x) => x[1] != null).firstOrNull ?? m.firstOrNull;
  return v == null ? null : 'https://${v[2]}';
}

Future<void> incollaLink([ValueChanged<String> su = _riconosci]) async {
  final s = await chiedi('Incolla un link', 'Link della pagina del capo', ok: 'Continua', icon: L.link);
  if (s == null || s.isEmpty) return;
  final u = linkDa(s);
  if (u == null) return toast('Non è un link valido: copialo dalla pagina del capo', icon: L.triangleAlert);
  try {
    final s = await js('img', [u]);
    su(s);
  } catch (_) {
    // Shops block cross-site reads and a static site has no proxy.
    if (await conferma('Il negozio non condivide la foto', 'Questo sito non permette ad altre app di leggere la pagina del capo. Salva la foto o fai uno screenshot e sceglila dalla galleria.', 'Scegli dalla galleria')) daGalleria(su);
  }
}

const _nomi = ['Giacca', 'Pantaloni', 'T-shirt', 'Maglione', 'Scarpe', 'Borsa', 'Vestito', 'Camicia'];
const _pk = ['jacket', 'pants', 'tee', 'tee', 'shoes', 'bag', 'dress', 'shirt'];
final _esempi = Store.capiEsempio();

const _nomiPk = {'hat': 'Cappello', 'skirt': 'Gonna', 'coat': 'Cappotto', 'hoodie': 'Felpa'};

/// "Camicia" + "nero" -> "Camicia nera"; colours borrowed from things (panna, blu, bordeaux…) never change.
String conColore(String nome, String col) {
  final plur = nome == 'Pantaloni' || nome == 'Scarpe', fem = nome == 'Scarpe' || nome == 'T-shirt' || nome.endsWith('a');
  if (const ['nero', 'bianco', 'grigio', 'rosso', 'giallo', 'azzurro'].contains(col)) {
    final r = col.substring(0, col.length - 1);
    if (!plur) return '$nome $r${fem ? 'a' : 'o'}';
    if (fem) return '$nome $r${col == 'bianco' ? 'he' : 'e'}';
    return '$nome ${col == 'grigio' ? 'grigi' : '$r${col == 'bianco' ? 'hi' : 'i'}'}';
  }
  if (plur && const ['verde', 'marrone', 'arancione', 'celeste'].contains(col)) return '$nome ${col.substring(0, col.length - 1)}i';
  return '$nome $col';
}

/// Draft of a scanned garment: the photo model when it answered, else the closest catalogue garment, else a plain guess.
Capo bozza(Map m, Map? ia) {
  final tipo = tipi['${ia?['tipo']}'.toLowerCase()];
  final int cat = tipo?.$1 ?? m['cat'];
  final label = '${m['label']}'.toLowerCase();
  final pk = tipo?.$2 ?? ('${m['pk'] ?? ''}' != '' ? '${m['pk']}' : cat == 5 && RegExp('hat|bonnet|cap|sombrero').hasMatch(label) ? 'hat' : cat == 1 && label.contains('skirt') ? 'skirt' : _pk[cat]);
  final n = m['n'], vic = n is int && n >= 0 && n < _esempi.length && _esempi[n].cat == cat ? _esempi[n] : null;
  List<String> f(String k, List<String> ok, List<String>? vicino, List<String> base) {
    final l = [for (final x in ia?[k] is List ? ia![k] as List : const []) if (ok.contains(x)) x as String];
    return l.isNotEmpty ? l : [...vicino ?? base];
  }
  return Capo(
    id: 'u${DateTime.now().millisecondsSinceEpoch}x${_n++}',
    nome: tipo != null && ia?['nome'] is String && ia!['nome'] != '' ? ia['nome'] : conColore(cat == 0 && pk == 'hoodie' ? 'Giacca' : _nomiPk[pk] ?? _nomi[cat], '${m['col']}'),
    cat: cat,
    pk: pk,
    hex: m['hex'],
    casa: app.casa,
    foto: true,
    taglia: cat == 5 ? 'Unica' : prima(cat == 4 ? app.taglieScarpe : cat == 1 ? app.tagliePant : app.taglieTop),
    stag: f('stagioni', stagioni, vic?.stag, switch (cat) { 0 || 3 => ['Autunno', 'Inverno'], 2 => ['Primavera', 'Estate'], _ => ['Primavera', 'Autunno'] }),
    occ: f('occasioni', occasioni, vic?.occ, [app.occ]),
    dress: f('dresscode', dresscode, vic?.dress, ['Casual']),
  );
}

/// Null = no garment in the photo, true = ask to check it. The device only knows garments, so to it even a hand looks like one:
/// Relook AI has the last word, and when it was asked but did not answer nothing is certain. `certo`: a catalogue garment framed in the 3D room.
bool? daControllare(Map m, Map? ia, String? motivo, bool chiesto) {
  if (m['certo'] == true) return false;
  final tipo = '${ia?['tipo']}'.toLowerCase(), si = tipi.containsKey(tipo);
  if (!si && (motivo != null || tipo == 'nessuno')) return null;
  return m['bg'] != true || (ia == null ? chiesto || m['dubbio'] == true : !si);
}

/// Denim by name, or by the closest catalogue garment of the same kind: in a blurred photo its weave is gone and the image model would draw plain cotton.
bool sembraDenim(Map m, Map? ia) {
  final n = m['n'], v = n is int && n >= 0 && n < _esempi.length ? _esempi[n] : null;
  return haTinta('${ia?['nome']}', 'Denim') || (v != null && v.cat == tipi['${ia?['tipo']}'.toLowerCase()]?.$1 && haTinta(v.nome, 'Denim'));
}

Future<void> salvaFoto(Capo c, String img) async {
  foto[c.id] = dataUrl(img);
  try {
    await js('put', [c.id, img]);
  } catch (_) {
    toast('Foto di “${c.nome}” non salvata: sparirà quando chiudi Relook. Libera spazio e riprova', icon: L.triangleAlert);
  }
}

/// Scan animation while the models run, then the review: with many garments each one can be fixed or dropped before saving.
class Riconosco extends StatefulWidget {
  final String img;
  final bool multi;
  final void Function(List<(Capo, String)>)? onFatto;
  const Riconosco(this.img, {super.key, this.multi = false, this.onFatto});
  @override
  State<Riconosco> createState() => _RiconoscoState();
}

class _RiconoscoState extends State<Riconosco> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat(reverse: true);
  late final bytes = dataUrl(widget.img);
  List<({Capo c, String img, Uint8List b, bool dubbio})>? r;
  String ko = ''; // why it failed
  String foto = '', stirata = ''; // one garment only: its cutout, and the same made straight and ironed
  bool stiro = false;
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final attesa = Future.delayed(const Duration(milliseconds: 900));
    try {
      final j = jsonDecode(await js('analyze', [widget.img, widget.multi, Ia.taglio]));
      final motivo = j['motivo'] as String?;
      var denim = false;
      var tipo = ''; // what Relook AI saw: a guess of the device is not enough to redraw a garment
      final l = (await Future.wait([
        for (final m in j['capi'] as List)
          () async {
            final ia = await Ia.riconosci(widget.multi ? m['img'] : widget.img).timeout(const Duration(seconds: 15), onTimeout: () => null);
            final d = daControllare(m, ia, motivo, Ia.foto && Ia.attiva);
            if (m['certo'] != true && tipi.containsKey('${ia?['tipo']}'.toLowerCase())) {
              tipo = '${ia!['tipo']}'.toLowerCase();
              denim = sembraDenim(m, ia);
            }
            return d == null ? null : (c: bozza(m, ia), img: m['img'] as String, b: dataUrl(m['img']), dubbio: d);
          }(),
      ])).nonNulls.toList();
      await attesa;
      if (mounted) setState(() {
        r = l;
        if (l.isEmpty) ko = motivo ?? 'niente';
      });
      if (!widget.multi && l.isNotEmpty && tipo.isNotEmpty) _stira(l.first.img, tipo, l.first.c.cat, denim).ignore();
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => ko = 'errore');
    }
  }

  Future<void> _stira(String img, String tipo, int cat, bool denim) async {
    if (!mounted || Ia.taglio.isEmpty) return;
    setState(() => stiro = true);
    final s = await Ia.stira(img, tipo, cat, denim).catchError((_) => '');
    if (!mounted) return;
    setState(() {
      stiro = false;
      foto = img;
      stirata = s;
    });
    if (s.isNotEmpty) _usa(s);
  }

  void _usa(String img) => setState(() => r = [(c: r!.first.c, img: img, b: dataUrl(img), dubbio: r!.first.dubbio)]);

  void _fatto() => widget.onFatto != null ? widget.onFatto!([for (final x in r!) (x.c, x.img)]) : go(ModificaCapo(r!.first.c, img: r!.first.img), bar: false, replace: true);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = r != null && ko.isEmpty, dubbi = ok ? r!.where((x) => x.dubbio).length : 0;
    return Pagina(
      bar: false,
      titolo: ko.isNotEmpty ? 'Non riesco a riconoscerlo' : !ok ? 'Sto riconoscendo…' : widget.multi ? (r!.length == 1 ? '1 capo trovato' : '${r!.length} capi trovati') : dubbi > 0 ? 'Controlla il capo' : 'Riconosciuto!',
      sotto: switch (ko) {
        'buio' => 'La foto è troppo scura. Riprova con più luce.',
        'piatto' => 'Non distinguo un capo dallo sfondo. Mettilo intero nell’inquadratura, su uno sfondo di un altro colore.',
        'niente' => 'Non trovo un capo. Mettilo al centro, intero, su uno sfondo diverso dal suo colore.',
        '' => !ok ? 'Rimuovo lo sfondo e rilevo categoria, colore e stagione' : widget.multi ? 'Tocca un capo per correggerlo, × per toglierlo.' : dubbi > 0 ? '${r!.first.c.nome}? Non sono sicuro: ${widget.onFatto == null ? 'verifica i dettagli nel prossimo passo' : 'se è sbagliato, torna indietro e prova un’altra foto'}.' : r!.first.c.nome,
        _ => 'Qualcosa è andato storto durante la lettura. Controlla la connessione e riprova.',
      },
      fondo: ko.isNotEmpty
          ? Column(children: [
              Btn('Riprova', icon: L.camera, onTap: () => widget.onFatto == null ? go(const Aggiungi(), bar: false, replace: true) : indietro()),
              const SizedBox(height: 10),
              Btn('Scegli un’altra foto', tono: Tono.vuoto, onTap: () async {
                final s = await js('pick', [false]);
                if (s.isNotEmpty) go(Riconosco(s, multi: widget.multi, onFatto: widget.onFatto), bar: false, replace: true);
              }),
            ])
          : Btn(ok && widget.multi ? (r!.length == 1 ? 'Aggiungi 1 capo' : 'Aggiungi ${r!.length} capi') : stiro ? 'Usa la foto così' : 'Continua', onTap: !ok || r!.isEmpty ? null : _fatto),
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 620),
          transitionBuilder: (w, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .86, end: 1.0).animate(CurvedAnimation(parent: a, curve: molla)), child: w)),
          child: !ok ? _scan() : widget.multi ? KeyedSubtree(key: const ValueKey(2), child: _tanti()) : SizedBox(key: const ValueKey(1), height: 420, child: _uno()),
        ),
        if (ok && stiro) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Raddrizzo e stiro la foto…', textAlign: TextAlign.center, style: t(13, 600, C.testo))),
        if (ok && stirata.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final (n, s) in [('Sistemata', stirata), ('Originale', foto)]) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChipX(n, h: 36, on: r!.first.img == s, onTap: () => _usa(s)))]),
          ),
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Sistemata dall’AI: qualche dettaglio può cambiare.', textAlign: TextAlign.center, style: t(12, 400, C.testo))),
        ],
      ],
    );
  }

  Widget _uno() => Stack(alignment: Alignment.center, children: [const CustomPaint(size: Size(280, 410), painter: BlobPainter()), Padding(padding: const EdgeInsets.all(40), child: AnimatedSwitcher(duration: const Duration(milliseconds: 420), child: Image.memory(r!.first.b, key: ValueKey(r!.first.img.hashCode))))]);

  Widget _tanti() => GridView.count(shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .86, children: [
        for (final (i, x) in r!.indexed)
          In(
            key: ValueKey(x.c.id),
            i: i,
            da: .6,
            child: Stack(fit: StackFit.expand, children: [
              Carta(
                pad: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                onTap: () => go(ModificaCapo(x.c, img: x.img, onBozza: (c) => setState(() => r![r!.indexWhere((y) => y.c.id == c.id)] = (c: c, img: x.img, b: x.b, dubbio: false))), bar: false),
                child: Column(children: [
                  Expanded(child: Image.memory(x.b)),
                  const SizedBox(height: 6),
                  Text(x.c.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, 600)),
                  Text(x.dubbio ? 'Da controllare' : categorie[x.c.cat], maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11, x.dubbio ? 600 : 400, x.dubbio ? C.bordeaux : C.testo)),
                ]),
              ),
              Positioned(right: 6, top: 6, child: Tondo(L.x, label: 'Togli ${x.c.nome}', s: 34, onTap: () => setState(() => r!.removeWhere((y) => y.c.id == x.c.id)))),
            ]),
          ),
      ]);

  Widget _scan() => ClipRRect(
        key: const ValueKey(0),
        borderRadius: BorderRadius.circular(40),
        child: SizedBox(
          height: 420,
          child: Stack(fit: StackFit.expand, children: [
            Image.memory(bytes, fit: BoxFit.cover),
            if (ko.isEmpty)
              AnimatedBuilder(
                animation: a,
                builder: (_, _) {
                  final giu = a.status == AnimationStatus.forward;
                  return Align(
                    alignment: Alignment(0, Curves.easeInOut.transform(a.value) * 2 - 1),
                    child: Container(height: 90, decoration: BoxDecoration(gradient: LinearGradient(begin: giu ? Alignment.topCenter : Alignment.bottomCenter, end: giu ? Alignment.bottomCenter : Alignment.topCenter, colors: const [Color(0x006b1937), Color(0x996b1937), Colors.white], stops: const [0, .96, 1]))),
                  );
                },
              ),
          ]),
        ),
      );
}

class CapoAggiunto extends StatelessWidget {
  final Capo c;
  final VoidCallback undo;
  const CapoAggiunto(this.c, this.undo, {super.key});
  @override
  Widget build(BuildContext context) {
    final l = abbinamenti(c);
    return Fatto(
      'Capo aggiunto!',
      '“${c.nome}” è ora in ${categorie[c.cat]}. ${l.isEmpty ? 'Aggiungi altri capi per creare abbinamenti.' : 'Ho già ${l.length} abbinamenti per te.'}',
      img: CapoImg(c),
      undo: () {
        undo();
        casaBase();
        toast('Capo non aggiunto', icon: L.undo2);
      },
      azioni: [
        Btn('Aggiungi un altro capo', icon: L.plus, onTap: () => go(const Aggiungi(), bar: false, replace: true)),
        if (l.isNotEmpty) Btn('Crea un outfit con questo capo', icon: L.layers, tono: Tono.chiaro, onTap: () => go(IlTuoOutfit(l.first, con: [c.id]), bar: false, replace: true)),
        Btn('Vai al guardaroba', tono: Tono.vuoto, onTap: () => vaiTab(1)),
      ],
    );
  }
}

List<Outfit> abbinamenti(Capo c) {
  final v = <String, Outfit>{};
  for (var i = 0; i < 6; i++) {
    final o = app.genera(c.occ.isEmpty ? app.occ : c.occ[i % c.occ.length], c.dress.firstOrNull ?? 'Casual', seed: i + 1, con: [c.id]);
    if (o != null && o.capi.contains(c.id) && o.capi.length > 1) v[o.id] = o;
  }
  return v.values.take(4).toList();
}

String prima(String taglie) => taglie.isEmpty ? '?' : taglie.split(' · ').first;
