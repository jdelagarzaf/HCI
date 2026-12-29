import 'package:flutter/material.dart';
import 'data.dart';
import 'icons.dart';
import 'main.dart';
import 'ponte.dart';
import 'ui.dart';

/// Already connected: swap the look live. Otherwise choose a device.
void provaVirtuale(Outfit o) {
  if (collegato.value != null) {
    collega(collegato.value!, o);
    toast(collegato.value == 'specchio' ? 'Look inviato allo Smart Mirror' : 'Look inviato agli occhiali', icon: L.scanFace);
    return;
  }
  go(ScegliProva(o), bar: false);
}

IconData iconaDispositivo(String tipo) => tipo == 'specchio' ? L.rectangleVertical : L.glasses;

class ScegliProva extends StatelessWidget {
  final Outfit o;
  const ScegliProva(this.o, {super.key});
  @override
  Widget build(BuildContext context) {
    Widget card(int i, IconData ic, String a, String b, VoidCallback f) => In(
          i: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Carta(onTap: f, pad: const EdgeInsets.all(20), child: Row(children: [
              Container(width: 58, height: 58, decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle), child: Icon(ic, color: C.crema, size: 28)),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(17, 700)), Text(b, style: t(13, 400, C.testo))])),
              const Icon(L.chevronRight, color: C.bordeaux, size: 20),
            ])),
          ),
        );
    void conn(Dispositivo d) => sim ? go(Connessione(d.tipo, o, id: d.id), bar: false, replace: true) : toast('Si prova nel simulatore 3D, aprendo Relook da computer', icon: L.info);
    return ListenableBuilder(listenable: app, builder: (_, _) => Pagina(titolo: 'Prova virtuale', sotto: 'Come vuoi vederti addosso “${o.nome}”?', bar: false, children: [
      SizedBox(height: 250, child: Stack(alignment: Alignment.center, children: [const CustomPaint(size: Size(175, 245), painter: BlobPainter()), Padding(padding: const EdgeInsets.all(12), child: OutfitView(o))])),
      const SizedBox(height: 16),
      if (!sim) ...[
        Carta(pad: const EdgeInsets.all(14), child: Row(children: [const Icon(L.info, size: 20, color: C.bordeaux), const SizedBox(width: 12), Expanded(child: Text('Occhiali e specchio si provano nel simulatore 3D: apri Relook da un computer. Da telefono puoi solo vedere le opzioni.', style: t(13, 500)))])),
        const SizedBox(height: 14),
      ],
      for (final (i, d) in app.dispositivi.indexed) card(i + 1, iconaDispositivo(d.tipo), d.nome, tipiDispositivo[d.tipo]!.$2, () => conn(d)),
      if (app.dispositivi.isEmpty) ...[
        Text('Non hai ancora un dispositivo per la prova virtuale.', textAlign: TextAlign.center, style: t(14, 400, C.testo)),
        const SizedBox(height: 14),
        Btn('Aggiungi dispositivo', icon: L.plus, onTap: aggiungiDispositivo),
      ],
    ]));
  }
}

/// Asks for the kind of device and an optional name.
Future<void> aggiungiDispositivo() async {
  var tipo = tipiDispositivo.keys.first;
  final k = TextEditingController();
  final ok = await foglio<bool>((c) => StatefulBuilder(builder: (c, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Aggiungi dispositivo', textAlign: TextAlign.center, style: t(20, 700)),
        const SizedBox(height: 16),
        for (final e in tipiDispositivo.entries) Padding(padding: const EdgeInsets.only(bottom: 10), child: Scelta(e.value.$1, icon: iconaDispositivo(e.key), h: 56, on: tipo == e.key, onTap: () => set(() => tipo = e.key))),
        Campo(k, 'Nome, es. ${tipo == 'specchio' ? 'Specchio in camera' : 'Occhiali di casa'}', icon: L.pencil, onSubmit: (_) => Navigator.pop(c, true)),
        const SizedBox(height: 14),
        Btn('Aggiungi', icon: L.plus, onTap: () => Navigator.pop(c, true)),
        const SizedBox(height: 10),
        Btn('Annulla', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
      ])));
  if (ok != true) return;
  late Dispositivo d;
  final u = app.act(() => d = app.aggiungiDispositivo(tipo, k.text));
  toast('“${d.nome}” aggiunto ai dispositivi', undo: u, icon: iconaDispositivo(tipo));
}

class Connessione extends StatefulWidget {
  final String device;
  final String? id; // one of the user's devices
  final Outfit o;
  const Connessione(this.device, this.o, {super.key, this.id});
  @override
  State<Connessione> createState() => _ConnessioneState();
}

class _ConnessioneState extends State<Connessione> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat();
  @override
  void initState() {
    super.initState();
    collegato.addListener(_su);
    collega(widget.device, widget.o);
    WidgetsBinding.instance.addPostFrameCallback((_) => idCollegato.value = widget.id ?? app.dispositivi.where((d) => d.tipo == widget.device).firstOrNull?.id);
    suRifiuto = () {
      suRifiuto = null;
      indietro();
      toast('Collegamento rifiutato. Puoi riprovare quando vuoi', icon: L.info);
    };
  }

  void _smetti() {
    suRifiuto = null; // leaving on purpose
    invia({'type': 'disconnect'});
  }

  void _su() => mounted ? setState(() {}) : null;
  @override
  void dispose() {
    collegato.removeListener(_su);
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = collegato.value == widget.device, spec = widget.device == 'specchio';
    return Pagina(
      titolo: ok ? (spec ? 'Smart Mirror collegato' : 'Occhiali collegati') : 'Connessione in corso',
      sotto: ok ? 'Il look è già nel camerino. Ogni modifica dal telefono si vede subito.' : (spec ? 'Avvicinati allo specchio nel mondo 3D' : 'Passo 2/2 · Conferma l’accesso dal visore, nel mondo 3D'),
      bar: false,
      onBack: () {
        if (!ok) _smetti();
        indietro();
      },
      fondo: Column(children: [
        if (ok) ...[
          Btn('Scegli un altro look', icon: L.shirt, onTap: () => vaiTab(0)),
          const SizedBox(height: 10),
          Btn('Scollega', tono: Tono.vuoto, onTap: () {
            scollega();
            indietro();
          }),
        ] else
          Btn('Annulla', tono: Tono.vuoto, onTap: () {
            _smetti();
            indietro();
          }),
      ]),
      children: [
        const SizedBox(height: 50),
        if (ok) const Center(child: Festa()) else SizedBox(height: 230, child: AnimatedBuilder(animation: a, builder: (_, w) => CustomPaint(painter: _Onde(a.value), child: w), child: Center(child: Icon(spec ? L.rectangleVertical : L.glasses, size: 52, color: C.bordeaux)))),
      ],
    );
  }
}

class _Onde extends CustomPainter {
  final double v;
  _Onde(this.v);
  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 3; i++) {
      final x = (v + i / 3) % 1;
      c.drawCircle(s.center(Offset.zero), 44 + x * 72, Paint()..color = C.bordeaux.withValues(alpha: (1 - x) * .5)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    c.drawCircle(s.center(Offset.zero), 48, Paint()..color = C.giallo);
  }

  @override
  bool shouldRepaint(_Onde o) => true;
}

