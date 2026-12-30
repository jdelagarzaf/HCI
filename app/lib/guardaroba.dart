import 'dart:convert';
import 'package:flutter/material.dart';
import 'aggiungi.dart';
import 'crea.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'seconda_vita.dart';
import 'profilo.dart';
import 'shopping.dart' show Abbinamenti, apriProdotto;
import 'ui.dart';

class Guardaroba extends StatefulWidget {
  const Guardaroba({super.key});
  @override
  State<Guardaroba> createState() => _GuardarobaState();
}

class _GuardarobaState extends State<Guardaroba> {
  final q = TextEditingController();
  String? casa; // null = every home

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        if (casa != null && !app.case_.any((c) => c.nome == casa)) casa = null;
        final trovati = q.text.trim().isEmpty ? null : app.cerca(q.text, deposito: true), lav = app.daLavare.length;
        List<Capo> di(int i) => [for (final c in app.attivi) if (c.cat == i && (casa == null || c.casa == casa)) c];
        // The category cards take what is left of the screen, so the buttons below them show without scrolling.
        final cat = [for (var i = 0; i < categorie.length; i++) if (i != 6 || !app.uomo || di(i).isNotEmpty) i];
        final mq = MediaQuery.of(context), righe = (cat.length / 2).ceil(), att = app.inAttesa, dep = app.nelDeposito, due = att.isNotEmpty && dep.isNotEmpty;
        final alta = ((mq.size.height - mq.padding.vertical - 142 - 192 - (due ? 50 : att.isNotEmpty || dep.isNotEmpty ? 84 : 0)) / righe - 8).clamp(62.0, 112.0); // 142 = header and tab bar, 192 = chips, search, buttons and gaps
        return Pagina(titolo: 'Guardaroba', indietro_: false, children: [
          const SizedBox(height: 8),
          Row(children: [
            ChipX('Tutti', pieno: true, on: casa == null, onTap: () => setState(() => casa = null)),
            const SizedBox(width: 8),
            ChipX('Salvati', icon: L.heart, onTap: () => go(const Salvati())),
            const SizedBox(width: 8),
            Expanded(child: ChipX(casa ?? (app.casa.isEmpty ? 'Aggiungi casa' : app.casa), icon: L.mapPin, tendina: true, on: casa != null, onTap: () async {
              if (app.case_.isEmpty) return aggiungiCitta();
              final v = await scegli('Dove si trovano?', ['Tutte le case', for (final c in app.case_) c.nome], ora: casa ?? 'Tutte le case');
              if (v != null) setState(() => casa = v == 'Tutte le case' ? null : v);
            })),
          ]),
          const SizedBox(height: 8),
          campoCerca(q, () => setState(() {}), h: 40),
          const SizedBox(height: 10),
          if (trovati != null) ...[
            Text(trovati.isEmpty ? 'Nessun capo trovato' : '${trovati.length} capi trovati', style: t(13, 600, C.testo)),
            const SizedBox(height: 10),
            GrigliaCapi(trovati),
          ] else ...[
            if (due) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
              Expanded(child: Btn('In attesa · ${att.length}', icon: L.clock, h: 42, fs: 13, tono: Tono.chiaro, onTap: () => go(const InAttesa()))),
              const SizedBox(width: 10),
              Expanded(child: Btn('Nel deposito · ${dep.length}', icon: L.archive, h: 42, fs: 13, tono: Tono.chiaro, onTap: () => go(const Deposito()))),
            ])),
            if (!due && att.isNotEmpty) riga(L.clock, 'In attesa · ${att.length}', att.length == 1 ? '“${att.first.nome}”: conferma o annulla' : 'Capi regalati o donati da confermare', () => go(const InAttesa())),
            if (!due && dep.isNotEmpty) riga(L.archive, 'Nel deposito · ${dep.length}', 'Capi messi via con il cambio di stagione', () => go(const Deposito())),
            griglia(gap: 8, [
              for (final i in cat)
                In(
                  i: i,
                  child: Carta(
                    pad: EdgeInsets.zero,
                    onTap: () => go(Categoria(i, casa: casa)),
                    child: SizedBox(
                      height: alta,
                      child: Column(children: [
                        const SizedBox(height: 6),
                        Expanded(child: di(i).isEmpty ? const Icon(L.plus, color: C.bordo) : Center(child: CapoImg(di(i).firstWhere((c) => c.id == catCover[i], orElse: () => di(i).first)))),
                        const SizedBox(height: 4),
                        Text(app.categoria(i), style: t(11, 600)),
                        const SizedBox(height: 5),
                      ]),
                    ),
                  ),
                ),
            ]),
            Btn('Cambio di stagione', h: 42, tono: Tono.chiaro, onTap: () => go(const CambioStagione(), bar: false)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Btn('$lav cap${lav == 1 ? 'o' : 'i'} a lavare', h: 42, tono: Tono.chiaro, onTap: () => go(const DaLavare()))),
              const SizedBox(width: 10),
              Expanded(child: Btn('Capi che non usi più', h: 42, tono: Tono.chiaro, fs: 13, onTap: () => go(const CapiFermi()))),
            ]),
          ],
        ]);
      });
}

final nessuno = Padding(padding: const EdgeInsets.all(24), child: Text('Nessun capo trovato', textAlign: TextAlign.center, style: t(14, 600, C.testo)));

Widget griglia(List<Widget> l, {double gap = 12}) => Column(children: [
      for (var i = 0; i < l.length; i += 2) Padding(padding: EdgeInsets.only(bottom: gap), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: l[i]), const SizedBox(width: 12), Expanded(child: i + 1 < l.length ? l[i + 1] : const SizedBox())])),
    ]);

Widget riga(IconData ic, String a, String b, VoidCallback f, {Widget? coda}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Carta(
        pad: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        onTap: f,
        child: Row(children: [
          Container(width: 38, height: 38, decoration: const BoxDecoration(color: Color(0xfff5ece1), shape: BoxShape.circle), child: Icon(ic, size: 18, color: C.bordeaux)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(14, 600)), if (b.isNotEmpty) Text(b, style: t(12, 400, C.testo))])),
          coda ?? const Icon(L.chevronRight, size: 18, color: C.bordeaux),
        ]),
      ),
    );

class GrigliaCapi extends StatelessWidget {
  final List<Capo> l;
  final Set<String> sel;
  final ValueChanged<Capo>? onTap;
  const GrigliaCapi(this.l, {super.key, this.sel = const {}, this.onTap});
  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .92),
        itemCount: l.length,
        itemBuilder: (_, i) {
          final c = l[i];
          return In(
            i: i % 8,
            child: Stack(fit: StackFit.expand, children: [
              CapoCard(c, w: double.infinity, h: double.infinity, on: sel.contains(c.id), box: onTap != null, onTap: () => onTap != null ? onTap!(c) : go(DettaglioCapo(c))),
              if (c.attesa.isNotEmpty) const Positioned(left: 10, top: 10, child: Icon(L.clock, size: 16, color: C.bordeaux, semanticLabel: 'In attesa')) else if (c.deposito && !c.desiderato) const Positioned(left: 10, top: 10, child: Icon(L.archive, size: 16, color: C.bordeaux, semanticLabel: 'Nel deposito')) else if (c.lavare) const Positioned(left: 10, top: 10, child: Icon(L.washingMachine, size: 16, color: C.bordeaux)),
              if (c.salvato && onTap == null) const Positioned(right: 10, top: 10, child: Icon(L.heart, size: 16, color: C.bordeaux)),
            ]),
          );
        },
      );
}

class Categoria extends StatefulWidget {
  final int cat;
  final String? casa;
  const Categoria(this.cat, {super.key, this.casa});
  @override
  State<Categoria> createState() => _CategoriaState();
}

class _CategoriaState extends State<Categoria> {
  int f = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = [for (final c in app.attivi) if (c.cat == widget.cat && (widget.casa == null || c.casa == widget.casa) && switch (f) { 1 => c.salvato, 2 => c.lavare, 3 => app.fermi.contains(c), _ => true }) c];
        return Pagina(titolo: app.categoria(widget.cat), children: [
          SizedBox(height: 32, child: ListView(scrollDirection: Axis.horizontal, children: [for (final (i, n) in const ['Tutti', 'Salvati', 'Da lavare', 'Fermi'].indexed) Padding(padding: const EdgeInsets.only(right: 8), child: ChipX(n, pieno: true, on: f == i, onTap: () => setState(() => f = i)))])),
          const SizedBox(height: 16),
          l.isEmpty ? vuoto('Nessun capo qui', 'Aggiungine uno con una foto.', 'Aggiungi un capo', () => go(const Aggiungi(), bar: false)) : GrigliaCapi(l, key: ValueKey(f)),
        ]);
      });
}

Widget vuoto(String a, String b, String btn, VoidCallback f) => Padding(padding: const EdgeInsets.fromLTRB(30, 60, 30, 0), child: Column(children: [iconaGruccia(C.bordeaux), const SizedBox(height: 14), Text(a, style: t(17, 700)), const SizedBox(height: 4), Text(b, textAlign: TextAlign.center, style: t(13, 400, C.testo)), const SizedBox(height: 18), Btn(btn, onTap: f)]));

class DettaglioCapo extends StatelessWidget {
  final Capo c0;
  const DettaglioCapo(this.c0, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (ctx, _) {
        final attuale = app.capo(c0.id), presente = attuale != null, c = attuale ?? c0; // undo rebuilds the objects
        Widget stat(String a, String b) => Expanded(child: Statistica(a, b));
        return Pagina(children: [
          const SizedBox(height: 14),
          Carta(
            pad: EdgeInsets.zero,
            child: SizedBox(
              height: 310,
              child: Stack(alignment: Alignment.center, children: [
                Padding(padding: const EdgeInsets.all(30), child: In(da: .8, child: CapoImg(c))),
                if (!c.desiderato) Positioned(right: 14, top: 14, child: Tondo(L.heart, label: 'Salva', s: 44, bg: c.salvato ? C.bordeaux : C.crema, fg: c.salvato ? Colors.white : C.bordeaux, onTap: !presente ? null : () => app.act(() => c.salvato = !c.salvato))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Text(c.nome, style: t(25, 700)),
          Text('${app.categoria(c.cat)} · Taglia ${c.taglia}${c.brand.isEmpty ? '' : ' · ${c.brand}'}', style: t(13, 400, C.testo)),
          const SizedBox(height: 10),
          for (final (n, l) in [('Stagione', c.stag), ('Occasione', c.occ), ('Dresscode', c.dress), ('Altri tag', c.tag)])
            if (l.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 7), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 78, child: Padding(padding: const EdgeInsets.only(top: 5), child: Text(n, style: t(12, 500, C.testo)))),
              Expanded(child: Wrap(spacing: 7, runSpacing: 7, children: [for (final x in l) Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(14)), child: Text(x, style: t(11.5, 600)))])),
            ])),
          const SizedBox(height: 16),
          if (presente && fotoLette && c.foto && foto[c.id] == null) ...[
            Text('La foto di questo capo non è più su questo dispositivo.', style: t(13, 400, C.testo)),
            const SizedBox(height: 10),
            Btn('Rimetti la foto', icon: L.camera, onTap: () => rimettiFoto(c)),
            const SizedBox(height: 10),
          ],
          if (c.desiderato) ...[
            Text('È nei Desideri: non fa parte del tuo guardaroba finché non lo compri.', style: t(13, 400, C.testo)),
            const SizedBox(height: 14),
            if (foto[c.id] case final b?) ...[
              Btn('Abbinamenti e acquisto', icon: L.layers, onTap: !presente ? null : () => go(Abbinamenti(c, 'data:image/webp;base64,${base64Encode(b)}'), bar: false)),
              const SizedBox(height: 10),
            ],
            Btn('Togli dai Desideri', icon: L.trash2, tono: Tono.chiaro, onTap: !presente ? null : () {
              final u = app.act(() => app.rimuovi(c.id));
              if (ctx.mounted) Navigator.of(ctx).pop();
              toast('“${c.nome}” tolto dai Desideri', undo: u, icon: L.heart);
            }),
          ] else ...[
          if (c.deposito) ...[
            Text('È nel deposito: non entra negli outfit finché non lo rimetti nell’armadio.', style: t(13, 400, C.testo)),
            const SizedBox(height: 10),
            Btn('Rimetti nell’armadio', icon: L.undo2, onTap: !presente ? null : () => rimetti([c])),
            const SizedBox(height: 10),
          ],
          if (c.attesa.isNotEmpty) ...[CartaAttesa(c, onVia: () => nav.currentState!.pop()), const SizedBox(height: 10)],
          Row(children: [stat('${c.volte}', 'volte indossato'), const SizedBox(width: 8), stat(c.ultimoTxt, 'ultimo uso'), const SizedBox(width: 8), stat(c.casa.isEmpty ? '—' : c.casa, 'dove si trova')]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn('Modifica', icon: L.penLine, tono: Tono.chiaro, onTap: !presente ? null : () => go(ModificaCapo(c), bar: false))),
            if (c.attesa.isEmpty) const SizedBox(width: 10),
            if (c.attesa.isEmpty) Expanded(child: Btn('Seconda vita', icon: L.refreshCw, tono: Tono.chiaro, fs: 13, onTap: !presente ? null : () => secondaVita(c))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn(c.lavare ? 'È pulito' : 'Da lavare', icon: L.washingMachine, tono: Tono.chiaro, onTap: !presente ? null : () {
              final era = c.lavare, u = app.act(() => era ? app.pulisci([c.id]) : c.lavare = true);
              toast('“${c.nome}” segnato come ${era ? 'pulito' : 'da lavare'}', undo: u);
            })),
            const SizedBox(width: 10),
            Expanded(child: Btn('Rimuovi capo', icon: L.trash2, tono: Tono.chiaro, fs: 13, onTap: !presente ? null : () async {
              if (!await conferma('Rimuovere il capo?', 'Sei sicuro di voler rimuovere “${c.nome}” dal tuo guardaroba?', 'Rimuovi capo')) return;
              if (app.capo(c.id) == null) return;
              final u = app.act(() => app.rimuovi(c.id));
              if (ctx.mounted) Navigator.of(ctx).pop();
              toast('“${c.nome}” rimosso dal guardaroba', undo: u);
            })),
          ]),
          const SizedBox(height: 10),
          if (!c.deposito) Btn('Crea outfit con questo capo', onTap: !presente ? null : () {
            final l = abbinamenti(c);
            l.isEmpty ? toast('Servono altri capi puliti per un abbinamento', icon: L.info) : go(IlTuoOutfit(l.first, con: [c.id]), bar: false);
          }),
          ],
        ]);
      });
}

/// Edits a garment, or confirms a freshly scanned one when [img] is given.
class ModificaCapo extends StatefulWidget {
  final Capo c;
  final String? img;
  final void Function(Capo, VoidCallback undo)? onSalva;
  final ValueChanged<Capo>? onBozza; // scan review: hands the edited garment back without saving it
  const ModificaCapo(this.c, {super.key, this.img, this.onSalva, this.onBozza});
  @override
  State<ModificaCapo> createState() => _ModificaCapoState();
}

class _ModificaCapoState extends State<ModificaCapo> {
  late final Capo c = Capo.from(widget.c.toJson());
  late final nome = TextEditingController(text: c.nome), brand = TextEditingController(text: c.brand);
  late final nuovo = widget.img != null, bytes = nuovo ? dataUrl(widget.img!) : null;

  Widget _multi(String e, List<String> voci, List<String> sel) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        etichetta(e),
        Wrap(spacing: 7, runSpacing: 7, children: [for (final v in voci) ChipX(v, on: sel.contains(v), onTap: () => setState(() => sel.contains(v) ? sel.remove(v) : sel.add(v)))]),
      ]);

  void _salva() {
    if (nome.text.trim().isEmpty) return toast('Dai un nome al capo', icon: L.triangleAlert);
    c.nome = nome.text.trim();
    c.brand = brand.text.trim();
    if (widget.onBozza != null) {
      widget.onBozza!(c);
      return indietro();
    }
    if (nuovo) salvaFoto(c, widget.img!).ignore();
    final u = app.act(() {
      final i = app.capi.indexWhere((x) => x.id == c.id);
      i < 0 ? app.capi.insert(0, c) : app.capi[i] = c;
    });
    if (widget.onSalva != null) return widget.onSalva!(c, u);
    if (nuovo) {
      go(CapoAggiunto(c, u), bar: false, replace: true);
      return;
    }
    indietro();
    toast('Modifiche salvate', undo: u);
  }

  @override
  Widget build(BuildContext context) => Pagina(
        titolo: nuovo ? 'Dettagli' : 'Modifica capo',
        sotto: nuovo ? 'Controlla quello che ho riconosciuto.' : null,
        bar: false,
        fondo: Btn(widget.onBozza != null ? 'Fatto' : nuovo ? 'Aggiungi al guardaroba' : 'Salva modifiche', icon: L.check, onTap: _salva),
        children: [
          SizedBox(height: 170, child: bytes != null ? Image.memory(bytes!) : CapoImg(c)),
          etichetta('NOME'),
          Campo(nome, 'Es. Maglione panna'),
          etichetta('CATEGORIA'),
          Wrap(spacing: 7, runSpacing: 7, children: [for (final (i, n) in categorie.indexed) ChipX(n, on: c.cat == i, onTap: () => setState(() {
            c.cat = i;
            c.pk = const ['jacket', 'pants', 'tee', 'tee', 'shoes', 'bag', 'dress', 'shirt'][i];
          }))]),
          _multi('STAGIONE', stagioni, c.stag),
          _multi('OCCASIONE', [...occasioni, ...app.occasioniSue], c.occ),
          _multi('DRESSCODE', dresscode, c.dress),
          etichetta('TAG'),
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final x in c.tag) ChipX('$x  ×', on: true, onTap: () => setState(() => c.tag.remove(x))),
            ChipX('+ Aggiungi tag', onTap: () async {
              final v = await chiedi('Nuovo tag', 'Es. preferito', ok: 'Aggiungi', icon: L.tag);
              if (v != null && v.isNotEmpty && !c.tag.contains(v)) setState(() => c.tag.add(v));
            }),
          ]),
          etichetta('TAGLIA E MARCA'),
          Row(children: [
            ChipX('Taglia ${c.taglia}', h: 44, onTap: () async {
              final v = await scegli('Taglia', c.cat == 4 ? ['36', '37', '38', '39', '40', '41', '42', '43', '44'] : c.cat == 1 ? ['38', '40', '42', '44', '46', '48'] : c.cat == 5 ? ['Unica'] : ['XS', 'S', 'M', 'L', 'XL'], ora: c.taglia);
              if (v != null) setState(() => c.taglia = v);
            }),
            const SizedBox(width: 8),
            Expanded(child: Campo(brand, 'Marca', h: 44)),
          ]),
          etichetta('DOVE SI TROVA'),
          Wrap(spacing: 7, runSpacing: 7, children: [for (final k in app.case_) ChipX(k.nome, icon: L.mapPin, on: c.casa == k.nome, onTap: () => setState(() => c.casa = k.nome))]),
        ],
      );
}

class CambioStagione extends StatefulWidget {
  const CambioStagione({super.key});
  @override
  State<CambioStagione> createState() => _CambioStagioneState();
}

class _CambioStagioneState extends State<CambioStagione> {
  late final st = app.stagioneOra();
  late final Set<String> via = app.stagioneFatta == st
      ? {for (final c in app.posseduti) if (c.deposito) c.id}
      : {for (final c in app.posseduti) if (c.stag.isNotEmpty && !c.stag.contains(st)) c.id};
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final fer = app.fermi, l = [for (final c in app.posseduti) if (!fer.contains(c) && c.attesa.isEmpty) c]; // undecided and pending garments stay out of both lists
        final tieni = [for (final c in l) if (!via.contains(c.id)) c], metti = [for (final c in l) if (via.contains(c.id)) c];
        Widget fila(List<Capo> l) => SizedBox(height: 130, child: ListView.builder(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, itemCount: l.length, itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(right: 9), child: CapoCard(l[i], onTap: () => setState(() => via.contains(l[i].id) ? via.remove(l[i].id) : via.add(l[i].id))))));
        Widget sez(String a, String b, List<Capo> l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$a · ${l.length}', style: t(16, 700)), Text(b, style: t(12, 400, C.testo)), const SizedBox(height: 10), l.isEmpty ? Text('Niente qui', style: t(13, 400, C.testo)) : fila(l), const SizedBox(height: 14)]);
        return Pagina(
          titolo: 'È il momento del cambio di stagione',
          sotto: 'Tocca un capo per spostarlo da una lista all’altra.',
          bar: false,
          fondo: Btn('Conferma', icon: L.check, onTap: () {
            final u = app.act(() {
              for (final c in l) {
                c.deposito = via.contains(c.id);
              }
              app.stagioneFatta = st;
            });
            indietro();
            toast('Cambio di stagione salvato.', undo: u);
          }),
          children: [
            sez('Tieni', 'restano nell’armadio', tieni),
            sez('Metti via', 'vanno nel deposito', metti),
            if (fer.isNotEmpty) riga(L.recycle, 'Da decidere', '${fer.length == 1 ? '1 capo fermo' : '${fer.length} capi fermi'} da oltre 3 mesi: ${fer.length == 1 ? 'resta' : 'restano'} nell’armadio finché non decidi', () => go(const CapiFermi())),
          ],
        );
      });
}

/// Garments put away with the season change.
class Deposito extends StatelessWidget {
  const Deposito({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = app.nelDeposito;
        return Pagina(titolo: 'Nel deposito', sotto: 'Capi messi via con il cambio di stagione. Non entrano negli outfit finché non li rimetti nell’armadio.', children: [
          if (l.isEmpty) vuoto('Il deposito è vuoto', 'Tutti i tuoi capi sono nell’armadio.', 'Torna indietro', indietro) else ...[
            GrigliaCapi(l),
            const SizedBox(height: 16),
            Btn('Rimetti tutti nell’armadio', icon: L.undo2, tono: Tono.chiaro, onTap: () => rimetti(l)),
          ],
        ]);
      });
}

void rimetti(List<Capo> l) {
  final u = app.act(() {
    for (final c in l) {
      c.deposito = false;
    }
  });
  toast(l.length == 1 ? '“${l.first.nome}” è di nuovo nell’armadio' : '${l.length} capi di nuovo nell’armadio', undo: u);
}

class DaLavare extends StatefulWidget {
  const DaLavare({super.key});
  @override
  State<DaLavare> createState() => _DaLavareState();
}

class _DaLavareState extends State<DaLavare> {
  final sel = <String>{};
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = app.daLavare;
        sel.retainAll(l.map((c) => c.id).toSet());
        return Pagina(
          titolo: 'Capi da lavare',
          sotto: 'Esclusi dalle proposte di Oggi finché non li segni puliti. Entrano in lista dopo 3 utilizzi.',
          fondo: Btn(sel.isEmpty ? 'Segna come puliti' : 'Segna come puliti (${sel.length})', icon: L.sparkles, onTap: sel.isEmpty ? null : () {
            final n = sel.length, nome = app.capo(sel.first)?.nome, u = app.act(() => app.pulisci(sel.toList()));
            toast(n == 1 ? '“$nome” segnato come pulito' : '$n capi segnati come puliti', undo: u);
          }),
          children: [
            for (final (i, c) in l.indexed)
              In(
                key: ValueKey(c.id),
                i: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Carta(
                    pad: const EdgeInsets.all(12),
                    on: sel.contains(c.id),
                    onTap: () => setState(() => sel.contains(c.id) ? sel.remove(c.id) : sel.add(c.id)),
                    child: Row(children: [SizedBox(width: 58, height: 62, child: CapoImg(c)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.nome, style: t(14, 600)), Text('${c.usi} utilizzi · ultimo ${c.ultimoTxt}', style: t(12, 400, C.testo))])), Spunta(sel.contains(c.id))]),
                  ),
                ),
              ),
            if (l.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text('Tutto pulito.', textAlign: TextAlign.center, style: t(15, 600))),
            Btn('Aggiungi capo a lavare', icon: L.plus, tono: Tono.chiaro, onTap: () => go(const ScegliDaLavare(), bar: false)),
          ],
        );
      });
}

class ScegliDaLavare extends StatefulWidget {
  const ScegliDaLavare({super.key});
  @override
  State<ScegliDaLavare> createState() => _ScegliDaLavareState();
}

class _ScegliDaLavareState extends State<ScegliDaLavare> {
  final sel = <String>{};
  final q = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final l = [for (final c in q.text.trim().isEmpty ? app.attivi : app.cerca(q.text)) if (!c.lavare && c.cat != 5) c]..sort((a, b) => b.ultimo - a.ultimo);
    return Pagina(
        titolo: 'Scegli capi da lavare',
        bar: false,
        fondo: Btn(sel.isEmpty ? 'Conferma' : 'Conferma (${sel.length})', onTap: sel.isEmpty ? null : () {
          final u = app.act(() {
            for (final id in sel) {
              app.capo(id)?.lavare = true;
            }
          });
          indietro();
          toast(sel.length == 1 ? '“${app.capo(sel.first)?.nome}” segnato come da lavare' : '${sel.length} capi segnati come da lavare', undo: u);
        }),
        children: [
          campoCerca(q, () => setState(() {})),
          const SizedBox(height: 14),
          if (l.isEmpty) nessuno else GrigliaCapi(l, sel: sel, onTap: (c) => setState(() => sel.contains(c.id) ? sel.remove(c.id) : sel.add(c.id))),
        ],
      );
  }
}

class CapiFermi extends StatefulWidget {
  const CapiFermi({super.key});
  @override
  State<CapiFermi> createState() => _CapiFermiState();
}

class _CapiFermiState extends State<CapiFermi> {
  final q = TextEditingController();
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final tutti = app.fermi, trovati = q.text.trim().isEmpty ? null : app.cerca(q.text).toSet(), l = [for (final c in tutti) if (trovati?.contains(c) ?? true) c], anno = [for (final c in l) if (c.fermoGiorni >= 365) c], mesi = [for (final c in l) if (c.fermoGiorni < 365) c];
        List<Widget> sez(String n, List<Capo> l) => l.isEmpty ? [] : [
              Padding(padding: const EdgeInsets.fromLTRB(4, 8, 0, 10), child: Text(n, style: t(13.5, 500, C.testo))),
              griglia([
                for (final (i, c) in l.indexed)
                  In(
                    key: ValueKey(c.id),
                    i: i,
                    child: Carta(
                      pad: const EdgeInsets.all(8),
                      onTap: () => secondaVita(c),
                      child: Row(children: [
                        Container(width: 63, height: 92, padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(16)), child: CapoImg(c)),
                        const SizedBox(width: 7),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: t(12, 600)), const SizedBox(height: 3), Text(c.fermoTxt, style: t(10.5, 400, C.testo))])),
                        const Icon(L.chevronRight, size: 14, color: C.testo),
                      ]),
                    ),
                  ),
              ]),
            ];
        return Pagina(titolo: 'Capi che non usi più', children: [
          if (tutti.isNotEmpty) ...[campoCerca(q, () => setState(() {})), const SizedBox(height: 8)],
          ...sez('Da 1 anno e più', anno),
          ...sez('Da più di 3 mesi', mesi),
          if (tutti.isNotEmpty && l.isEmpty) nessuno,
          if (tutti.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Text('Nessun capo fermo.', textAlign: TextAlign.center, style: t(15, 600))),
        ]);
      });
}

class Salvati extends StatefulWidget {
  final int sez;
  const Salvati({super.key, this.sez = 1});
  @override
  State<Salvati> createState() => _SalvatiState();
}

class _SalvatiState extends State<Salvati> {
  late int a = widget.sez, b = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final capi = [for (final c in app.posseduti) if (c.salvato) c], look = [for (final o in app.looks) if (o.pref) o];
        final visti = app.desiderati;
        final des = [for (final p in b == 0 ? app.capiShop : app.lookShop) if (app.desideri.contains(p.id)) p];
        final w = a == 0
            ? (des.isEmpty && (b == 1 || visti.isEmpty) ? vuoto('Nessun desiderio', 'Salva ciò che ti piace dallo Shopping.', 'Continua', indietro) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (b == 0 && visti.isNotEmpty) ...[etichetta('FOTOGRAFATI DA TE'), GrigliaCapi(visti), const SizedBox(height: 18)],
                if (b == 0 && visti.isNotEmpty && des.isNotEmpty) etichetta('DALLO SHOPPING'),
                griglia([for (final p in des) CartaProdotto(p)]),
              ]))
            : b == 0
                ? (capi.isEmpty ? vuoto('Nessun capo preferito', 'Tocca il cuore su un capo.', 'Continua', indietro) : GrigliaCapi(capi))
                : (look.isEmpty ? vuoto('Nessun outfit preferito', 'Tocca il cuore su un outfit.', 'Continua', indietro) : griglia([for (final o in look) CartaOutfit(o)]));
        return Pagina(titolo: 'Salvati', children: [
          Row(children: [for (final (i, n) in const ['Desideri', 'Preferiti'].indexed) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChipX(n, h: 40, pieno: true, on: a == i, onTap: () => setState(() => a = i))))]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final (i, n) in const ['Capi', 'Outfit'].indexed) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChipX(n, pieno: true, on: b == i, onTap: () => setState(() => b = i)))]),
          const SizedBox(height: 16),
          KeyedSubtree(key: ValueKey('$a$b'), child: In(child: w)),
        ]);
      });
}

/// Shop photo straight from the store; a look shows its products side by side. Offline it falls back to the demo picture.
class FotoProdotto extends StatelessWidget {
  final Prodotto p;
  const FotoProdotto(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    if (p.articoli.isNotEmpty) {
      final l = p.articoli.take(4).toList();
      Widget riga(List<Prodotto> r) => Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, x) in r.indexed) ...[if (i > 0) const SizedBox(width: 3), Expanded(child: FotoProdotto(x))]]));
      return Column(children: [riga(l.sublist(0, 2)), const SizedBox(height: 3), riga(l.sublist(2))]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(p.foto, fit: BoxFit.cover, alignment: RegExp('^(Borsa|Ballerine|Mocassini|Sneakers|Scarponcini|Zaino)').hasMatch(p.nome) ? const Alignment(0, .5) : Alignment.topCenter, width: double.infinity, height: double.infinity, semanticLabel: p.nome, errorBuilder: (_, _, _) => p.capo.isEmpty ? const ColoredBox(color: C.crema, child: Icon(L.shirt, color: C.bordo)) : Image.asset('assets/capi/${p.capo}.webp', fit: BoxFit.contain)),
    );
  }
}

class CartaProdotto extends StatelessWidget {
  final Prodotto p;
  final double h;
  const CartaProdotto(this.p, {super.key, this.h = 130});
  void _apri() => p.articoli.isEmpty ? js('open', [p.url]).ignore() : apriProdotto(p);
  @override
  Widget build(BuildContext context) => Carta(
        pad: const EdgeInsets.all(12),
        onTap: _apri,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: h,
            child: Stack(fit: StackFit.expand, children: [
              FotoProdotto(p),
              Positioned(right: 0, top: 0, child: Tondo(L.heart, label: 'Desideri', s: 34, bg: app.desideri.contains(p.id) ? C.bordeaux : C.crema, fg: app.desideri.contains(p.id) ? Colors.white : C.bordeaux, onTap: () {
                final era = app.desideri.contains(p.id), u = app.act(() => era ? app.desideri.remove(p.id) : app.desideri.add(p.id));
                toast('“${p.nome}” ${era ? 'tolto dai' : 'aggiunto ai'} Desideri', undo: u, icon: L.heart);
              })),
            ]),
          ),
          const SizedBox(height: 8),
          Text(p.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, 600)),
          Text('${p.euro} · ${p.brand}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11.5, 400, C.testo)),
          const SizedBox(height: 8),
          Btn(p.articoli.isEmpty ? 'Vai al negozio' : 'Vedi i ${p.articoli.length} capi', h: 34, fs: 12, onTap: _apri),
        ]),
      );
}

class CartaOutfit extends StatelessWidget {
  final Outfit o;
  const CartaOutfit(this.o, {super.key});
  @override
  Widget build(BuildContext context) => Carta(
        pad: const EdgeInsets.all(10),
        onTap: () => go(DettaglioOutfit(o.id)),
        child: Column(children: [SizedBox(height: 160, child: OutfitView(o)), const SizedBox(height: 8), Text(o.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, 600)), Text(app.manca(o).isEmpty ? o.occ : 'Incompleto: manca ${app.manca(o)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11.5, 400, C.testo))]),
      );
}


/// One of the raised number tiles (profile, garment detail).
class Statistica extends StatelessWidget {
  final String a, b;
  final VoidCallback? onTap;
  const Statistica(this.a, this.b, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) => Carta(pad: const EdgeInsets.fromLTRB(4, 10, 4, 12), onTap: onTap, child: Column(children: [FittedBox(child: Text(a, maxLines: 1, style: t(18, 700))), const SizedBox(height: 3), Text(b, maxLines: 1, textAlign: TextAlign.center, style: t(10.5, 400, C.testo))]));
}
