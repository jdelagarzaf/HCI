import 'package:flutter/material.dart';
import 'data.dart';
import 'guardaroba.dart';
import 'home.dart';
import 'ia.dart';
import 'icons.dart';
import 'main.dart';
import 'ponte.dart';
import 'prova.dart';
import 'ui.dart';

const iconeOcc = {'Università': L.graduationCap, 'Ufficio': L.briefcase, 'Serata': L.moon, 'Sport': L.dumbbell, 'Aperitivo': L.martini, 'Festa': L.sparkles, 'Viaggio': L.plane, 'Cerimonia': L.church, 'Casa': L.house};

class CreaOccasione extends StatefulWidget {
  const CreaOccasione({super.key});
  @override
  State<CreaOccasione> createState() => _CreaOccasioneState();
}

class _CreaOccasioneState extends State<CreaOccasione> {
  String occ = app.occ, dr = app.dress.isEmpty ? app.stileMio : app.dress;
  final testo = TextEditingController();
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Per quale occasione?',
        bar: false,
        fondo: Column(children: [
          Btn('Generalo per me', icon: L.sparkles, onTap: () {
            if (testo.text.trim().isNotEmpty) {
              go(ChatAI(domanda: testo.text.trim()), bar: false);
              return;
            }
            final o = app.genera(occ, dr, seed: DateTime.now().second + 1);
            if (o == null) return toast('Servono più capi puliti', icon: L.info);
            go(IlTuoOutfit(o), bar: false);
          }),
          const SizedBox(height: 10),
          Btn('Scelgo io i capi', icon: L.hand, tono: Tono.chiaro, onTap: () => go(ScegliCapi(occ, dr), bar: false)),
        ]),
        children: [
          griglia([
            for (final (i, o) in app.occasioniMie.indexed)
              In(i: i, child: Scelta(o, icon: iconeOcc[o], on: occ == o, onTap: () => setState(() => occ = o))),
          ]),
          etichetta('DRESSCODE'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final d in dresscode) ChipX(d, h: 36, on: dr == d, onTap: () => setState(() => dr = d))]),
          const SizedBox(height: 16),
          Campo(testo, 'Descrivi cosa ti serve…', icon: L.sparkles),
        ],
      );
}

class ScegliCapi extends StatefulWidget {
  final String occ, dr;
  const ScegliCapi(this.occ, this.dr, {super.key});
  @override
  State<ScegliCapi> createState() => _ScegliCapiState();
}

class _ScegliCapiState extends State<ScegliCapi> {
  final sel = <String, Capo>{};
  final q = TextEditingController();
  static const sez = [('sopra', 'Maglie, camicie e felpe'), ('sotto', 'Pantaloni e Gonne'), ('abito', 'Vestiti'), ('scarpe', 'Calzature'), ('fuori', 'Giacche e Cappotti'), ('testa', 'Cappelli'), ('borsa', 'Borse')];
  @override
  Widget build(BuildContext context) {
    final ok = sel['scarpe'] != null && (sel['abito'] != null || (sel['sopra'] != null && sel['sotto'] != null));
    final visti = [for (final c in q.text.trim().isEmpty ? app.attivi : app.cerca(q.text)) if (!c.lavare) c];
    return Pagina(
      titolo: 'Scegli i capi',
      sotto: '${sel.length} capi selezionati${ok ? '' : ' · servono ${app.uomo ? 'sopra, sotto' : 'sopra e sotto (o un vestito)'} e scarpe'}',
      bar: false,
      fondo: Row(children: [
        Expanded(child: Btn('Annulla', tono: Tono.chiaro, onTap: indietro)),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: Btn('Vedi anteprima', onTap: !ok ? null : () => go(IlTuoOutfit(Outfit(id: 'm${DateTime.now().millisecondsSinceEpoch}', nome: '${widget.occ} ${widget.dr.toLowerCase()}', occ: widget.occ, dress: widget.dr, tag: [widget.occ, widget.dr], capi: [for (final c in sel.values) c.id])), bar: false))),
      ]),
      children: [
        campoCerca(q, () => setState(() {})),
        if (visti.isEmpty) nessuno,
        for (final (s, n) in sez)
          if (visti.any((c) => c.slot == s)) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 12, 0, 8), child: Text(s == 'sotto' ? app.categoria(1) : n, style: t(14, 700))),
            SizedBox(
              height: 128,
              child: Builder(builder: (_) {
                final l = [for (final c in visti) if (c.slot == s) c]..sort((a, b) => ((b.occ.contains(widget.occ) ? 3 : 0) + app.gusto(b)).compareTo((a.occ.contains(widget.occ) ? 3 : 0) + app.gusto(a)));
                return ListView.builder(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, itemCount: l.length, itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(right: 9), child: CapoCard(l[i], box: true, on: sel[s]?.id == l[i].id, onTap: () => setState(() {
                      if (sel[s]?.id == l[i].id) {
                        sel.remove(s);
                        return;
                      }
                      sel[s] = l[i];
                      if (s == 'abito') {
                        sel.remove('sopra');
                        sel.remove('sotto');
                      }
                      if (s == 'sopra' || s == 'sotto') sel.remove('abito');
                    }))));
              }),
            ),
          ],
      ],
    );
  }
}

class IlTuoOutfit extends StatefulWidget {
  final Outfit o;
  final List<String> con;
  const IlTuoOutfit(this.o, {super.key, this.con = const []});
  @override
  State<IlTuoOutfit> createState() => _IlTuoOutfitState();
}

class _IlTuoOutfitState extends State<IlTuoOutfit> {
  late Outfit o = widget.o.copy();
  late final nome = TextEditingController(text: o.nome);
  int seed = 1;
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Il tuo outfit',
        bar: false,
        fondo: Column(children: [
          Btn('Salva outfit', icon: L.check, onTap: () {
            if (nome.text.trim().isEmpty) return toast('Dai un nome all’outfit', icon: L.triangleAlert);
            final n = o.copy(id: 'm${DateTime.now().millisecondsSinceEpoch}')..nome = nome.text.trim()..mio = true;
            app.act(() => app.outfit.add(n));
            go(Fatto('Outfit salvato!', '“${n.nome}” è nei tuoi outfit per ${n.occ}.', img: OutfitView(n), azioni: [
              Btn('Indosso questo!', icon: L.check, onTap: () {
                vaiTab(0);
                indosso(n);
              }),
              Btn('I miei outfit', tono: Tono.chiaro, onTap: () {
                casaBase();
                go(const MieiOutfit());
              }),
              Btn('Torna a oggi', tono: Tono.vuoto, onTap: () => vaiTab(0)),
            ]), bar: false, replace: true);
          }),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn('Annulla', tono: Tono.chiaro, onTap: indietro)),
            const SizedBox(width: 8),
            Expanded(child: Btn('Rigenera', icon: L.refreshCw, tono: Tono.chiaro, onTap: () {
              final n = app.genera(o.occ, o.dress, seed: ++seed * 13, con: widget.con);
              if (n != null) setState(() => o = n..nome = nome.text);
            })),
          ]),
        ]),
        children: [
          SizedBox(
            height: 350,
            child: Stack(alignment: Alignment.center, children: [
              const CustomPaint(size: Size(240, 345), painter: BlobPainter()),
              AnimatedSwitcher(duration: const Duration(milliseconds: 520), transitionBuilder: (w, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(CurvedAnimation(parent: a, curve: molla)), child: w)), child: Padding(key: ValueKey(o.capi.join()), padding: const EdgeInsets.all(20), child: OutfitView(o))),
            ]),
          ),
          Row(children: [
            Expanded(child: Btn('Modifica', icon: L.penLine, tono: Tono.chiaro, h: 44, onTap: () => go(ModificaManuale(o, onFatto: (n) => setState(() => o = n)), bar: false))),
            const SizedBox(width: 8),
            Expanded(child: Btn('Prova', icon: L.scanFace, tono: Tono.chiaro, h: 44, onTap: () => provaVirtuale(o))),
          ]),
          etichetta('NOME OUTFIT'),
          Campo(nome, 'Es. Lunedì in ufficio'),
          etichetta('TAG'),
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final x in o.tag) ChipX('$x  ×', on: true, onTap: () => setState(() => o.tag.remove(x))),
            ChipX('+ Aggiungi tag', onTap: () async {
              final v = await chiedi('Nuovo tag', 'Es. esame', ok: 'Aggiungi', icon: L.tag);
              if (v != null && v.isNotEmpty && !o.tag.contains(v)) setState(() => o.tag.add(v));
            }),
          ]),
        ],
      );
}

class MieiOutfit extends StatefulWidget {
  const MieiOutfit({super.key});
  @override
  State<MieiOutfit> createState() => _MieiOutfitState();
}

class _MieiOutfitState extends State<MieiOutfit> {
  String f = 'Tutti';
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = [for (final o in app.miei) if (f == 'Tutti' || o.occ == f) o];
        return Pagina(titolo: 'I miei outfit', children: [
          SizedBox(height: 32, child: ListView(scrollDirection: Axis.horizontal, children: [for (final n in {'Tutti', for (final o in app.miei) o.occ}) Padding(padding: const EdgeInsets.only(right: 8), child: ChipX(n, pieno: true, on: f == n, onTap: () => setState(() => f = n)))])),
          const SizedBox(height: 16),
          griglia([for (final (i, o) in l.indexed) In(key: ValueKey(o.id), i: i, child: CartaOutfit(o))]),
          Btn('Nuovo outfit', icon: L.plus, tono: Tono.chiaro, onTap: () => go(const CreaOccasione(), bar: false)),
        ]);
      });
}

class DettaglioOutfit extends StatelessWidget {
  final String id;
  const DettaglioOutfit(this.id, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final o = app.look(id);
        if (o == null) return const Pagina();
        mostra(o);
        final manca = app.manca(o);
        return Pagina(titolo: o.nome, sotto: [o.occ, o.dress].join(' · '), children: [
          Tap(scala: .98, onTap: () => go(Composto(o)), child: SizedBox(height: 360, child: Stack(alignment: Alignment.center, children: [const CustomPaint(size: Size(250, 355), painter: BlobPainter()), Padding(padding: const EdgeInsets.all(18), child: OutfitView(o))]))),
          const SizedBox(height: 12),
          if (manca.isNotEmpty) ...[Text('Outfit incompleto: manca $manca. Finché non lo completi non compare in Oggi.', textAlign: TextAlign.center, style: t(13, 500, C.testo)), const SizedBox(height: 10), Btn('Completa l’outfit', icon: L.plus, onTap: () => go(ModificaManuale(o), bar: false))] else Btn('Indosso questo!', icon: L.check, onTap: () {
            vaiTab(0);
            indosso(o);
          }),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn('Modifica', icon: L.penLine, tono: Tono.chiaro, onTap: () => go(ModificaManuale(o), bar: false))),
            const SizedBox(width: 8),
            Expanded(child: Btn('Prova virtuale', icon: L.scanFace, tono: Tono.chiaro, fs: 13, onTap: () => provaVirtuale(o))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn('Rinomina', icon: L.pencil, tono: Tono.vuoto, onTap: () async {
              final v = await chiedi('Rinomina', 'Nome outfit', iniziale: o.nome);
              if (v != null && v.isNotEmpty) app.act(() => app.look(id)!.nome = v);
            })),
            const SizedBox(width: 8),
            Expanded(child: Btn('Elimina', icon: L.trash2, tono: Tono.vuoto, onTap: () {
              final u = app.act(() => app.outfit.removeWhere((x) => x.id == id));
              nav.currentState!.pop();
              toast('Outfit eliminato', undo: u);
            })),
          ]),
        ]);
      });
}

/// Assistant: AI service when configured, built-in rules otherwise.
class ChatAI extends StatefulWidget {
  final String? domanda;
  const ChatAI({super.key, this.domanda});
  @override
  State<ChatAI> createState() => _ChatAIState();
}

class _ChatAIState extends State<ChatAI> {
  final k = TextEditingController(), sc = ScrollController();
  bool pensa = false;
  int seed = 1;
  String _ult = '';
  final Map<int, Outfit> look = {};
  @override
  void initState() {
    super.initState();
    if (app.chat.isEmpty) app.chat.add(['ai', 'Ciao${app.nome.isEmpty ? '' : ' ${app.nome}'}! Dimmi dove vai o come ti senti e scelgo dal tuo armadio.']);
    if (widget.domanda != null) WidgetsBinding.instance.addPostFrameCallback((_) => _chiedi(widget.domanda!));
  }

  void _giu() => WidgetsBinding.instance.addPostFrameCallback((_) => sc.hasClients ? sc.animateTo(sc.position.maxScrollExtent, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic) : null);

  (String, Outfit?) _regole(String d) {
    final s = d.toLowerCase();
    String? trova(Map<String, String> m) => m.entries.where((e) => RegExp(e.key).hasMatch(s)).firstOrNull?.value;
    final occ = trova(const {'univers|lezione|esame': 'Università', 'uffici|lavor|colloqu|riunion': 'Ufficio', 'aperitiv': 'Aperitivo', 'serata|cena|appuntamento|sera': 'Serata', 'sport|palestr|corsa|allen': 'Sport', 'festa|complean|discotec': 'Festa', 'viagg|treno|aereo|weekend': 'Viaggio', 'cerimon|matrimon|laurea|battesim': 'Cerimonia'}) ?? app.occ;
    final dr = trova(const {'elegant|raffinat|chic': 'Elegante', 'formal|colloqu|cerimon|matrimon': 'Formale', 'sport|comod|palestr': 'Sportivo', 'casual|semplic': 'Casual'}) ?? (app.dress.isEmpty ? app.stileMio : app.dress);
    final col = RegExp('bordeaux|panna|denim|ner[oa]|bianc[oa]|verde|cammello|rosa|giall[oa]|blu|navy|grigi[oa]|ross[oa]|azzurr[oa]').firstMatch(s)?.group(0);
    final o = app.genera(occ, dr, seed: ++seed * 7 + DateTime.now().second, colore: col, cappotto: s.contains('cappotto') || s.contains('freddo'));
    if (o == null) return ('Per comporre un look mi servono più capi puliti nel guardaroba.', null);
    return ('Per $occ${app.meteo.noto ? ' con ${app.meteo.breve}' : ''} ti propongo ${app.pezzi(o).take(3).map((c) => c.nome.toLowerCase()).join(', ')}.${app.meteo.noto ? '' : ' Non conosco il meteo${app.case_.isEmpty ? ': aggiungi la tua città per tenerne conto' : ' di adesso'}.'}', o);
  }

  Future<void> _chiedi(String d) async {
    if (d.trim().isEmpty || pensa) return;
    k.clear();
    final storia = [...app.chat], q = _ult.isEmpty ? d : '$_ult $d';
    setState(() {
      app.chat.add(['io', d]);
      pensa = true;
    });
    _giu();
    final attesa = Future.delayed(const Duration(milliseconds: 700));
    final (testo, o) = await Ia.stylist(d, storia) ?? _regole(q);
    await attesa;
    if (occasioni.any((x) => d.toLowerCase().contains(x.toLowerCase()))) _ult = d;
    app.chat.add(['ai', testo]);
    if (app.chat.length > 40) app.chat.removeRange(0, app.chat.length - 40);
    if (!mounted) return app.save();
    setState(() {
      pensa = false;
      if (o != null) look[app.chat.length - 1] = o;
    });
    app.save();
    _giu();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Pagina(
      bar: false,
      profilo: false,
      azione: Tap(label: 'Impostazioni AI', onTap: () => go(const ImpostaIa(), bar: false).then((_) => mounted ? setState(() {}) : null), child: const Padding(padding: EdgeInsets.all(6), child: Icon(L.settings, color: C.bordeaux, size: 22))),
      body: Column(children: [
        Text('Relook AI', style: t(20, 700)),
        Text('Assistente di stile · ${app.meteo.breve} · ${Ia.attiva ? 'AI collegata' : 'sul dispositivo'}', style: t(12, 400, C.testo)),
        Expanded(
          child: ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 14, 18, 10), children: [
            for (final (i, m) in app.chat.indexed) ...[
              In(
                key: ValueKey('$i${m[1].length}'),
                child: Align(
                  alignment: m[0] == 'io' ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(constraints: const BoxConstraints(maxWidth: 290), margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), decoration: BoxDecoration(color: m[0] == 'io' ? C.bordeaux : C.crema, borderRadius: BorderRadius.circular(20)), child: Text(m[1], style: t(14, 400, m[0] == 'io' ? Colors.white : C.scuro))),
                ),
              ),
              if (look[i] != null)
                In(
                  i: 1,
                  da: .9,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12, right: 60),
                    child: Carta(child: Column(children: [
                      SizedBox(height: 210, child: OutfitView(look[i]!)),
                      const SizedBox(height: 10),
                      Text(look[i]!.nome, style: t(14, 700)),
                      const SizedBox(height: 10),
                      Row(children: [Expanded(child: Btn('Vedi look', h: 40, fs: 13, onTap: () => go(IlTuoOutfit(look[i]!), bar: false))), const SizedBox(width: 8), Expanded(child: Btn('Prova AR', h: 40, fs: 13, tono: Tono.chiaro, onTap: () => provaVirtuale(look[i]!)))]),
                    ])),
                  ),
                ),
            ],
            if (pensa) const Align(alignment: Alignment.centerLeft, child: Puntini()),
          ]),
        ),
        SizedBox(height: 34, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 18), children: [for (final c in const ['Più elegante', 'Con il cappotto', 'Cambia colori', 'Per una serata']) Padding(padding: const EdgeInsets.only(right: 8), child: ChipX(c, onTap: () => _chiedi(c)))])),
        Padding(padding: EdgeInsets.fromLTRB(18, 10, 18, (mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom : mq.padding.bottom) + 12), child: Campo(k, 'Chiedi a Relook AI…', h: 56, invio: true, onSubmit: _chiedi, coda: Invio(k, 'Invia', _chiedi))),
      ]),
    );
  }
}

class Puntini extends StatefulWidget {
  const Puntini({super.key});
  @override
  State<Puntini> createState() => _PuntiniState();
}

class _PuntiniState extends State<Puntini> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(20)),
        child: AnimatedBuilder(animation: a, builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 3; i++) Container(width: 7, height: 7, margin: const EdgeInsets.symmetric(horizontal: 2.5), decoration: BoxDecoration(shape: BoxShape.circle, color: C.bordeaux.withValues(alpha: .25 + .75 * (1 - ((a.value * 3 - i).abs()).clamp(0, 1)))))])),
      );
}
