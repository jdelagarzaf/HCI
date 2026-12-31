import 'dart:convert';
import 'package:flutter/material.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'ui.dart';

/// Garment types the photo model may answer with -> category and preset. Anything else is ignored.
const tipi = {'giacca': (0, 'jacket'), 'cappotto': (0, 'coat'), 'pantaloni': (1, 'pants'), 'gonna': (1, 'skirt'), 't-shirt': (2, 'tee'), 'maglione': (3, 'tee'), 'felpa': (3, 'hoodie'), 'scarpe': (4, 'shoes'), 'borsa': (5, 'bag'), 'cappello': (5, 'hat'), 'abito': (6, 'dress'), 'camicia': (7, 'shirt')};

/// Relook's own bridge (ponte/_worker.js). It needs no key: the second value only fills the field.
const ponte = ('https://relook-ai.pages.dev/v1', 'relook');

/// Address of ritaglio/worker.js once deployed (https://relook-ritaglio.NAME.workers.dev). Empty: cutouts are made on the device.
const ritaglio = 'https://relook-ritaglio.ruggi180405.workers.dev';

/// Relook's bridge. Everything has a local fallback, so null simply means "use the built-in rules".
class Ia {
  static const _k = 'relook.ia'; // kept apart from the wardrobe save
  static bool attiva = true, foto = true; // both switches are in Impostazioni e privacy
  static void load() {
    attiva = foto = true;
    try {
      final m = jsonDecode(lsGet(_k) ?? '{}');
      // Until 30/12/2026 "Riparti da zero" silently saved both switches off: without the mark of set() that is not the person's choice.
      if (m['v'] == null && m['url'] == '' && m['foto'] == false) return;
      attiva = m['url'] != ''; // empty = switched off; older saves may name another service, no longer offered
      foto = m['foto'] ?? true;
    } catch (_) {}
  }

  static void set(bool on, bool f) {
    attiva = on;
    foto = f;
    lsSet(_k, jsonEncode({'v': 2, 'url': on ? ponte.$1 : '', 'foto': f}));
  }

  static Future<Map?> _json(List messages) async {
    if (!attiva) return null;
    try {
      return leggiJson(await js('llm', [ponte.$1, ponte.$2, messages]));
    } catch (e) {
      debugPrint('ia: $e');
      return null;
    }
  }

  /// Picks garments for a request. Only names and ids of clean garments are sent.
  static Future<(String, Outfit?)?> stylist(String domanda, List<List<String>> storia) async {
    final l = [for (final c in app.attivi) if (c.libero) c]..sort((a, b) => (b.casa == app.casa ? 1 : 0) - (a.casa == app.casa ? 1 : 0));
    final m = await _json([
      {
        'role': 'system',
        'content': 'Sei Relook AI, assistente di stile. Rispondi in italiano, massimo 2 frasi, senza emoji. ${app.meteo.noto ? 'Meteo: ${app.meteo.breve}, probabilità di pioggia ${app.meteo.pioggiaOggi}%.' : 'Meteo sconosciuto: non nominarlo.'} ${app.stili.isEmpty ? '' : 'Stili preferiti: ${app.stili.join(', ')}. '}${app.colori.isEmpty ? '' : 'Colori amati: ${app.colori.join(', ')}. '}${app.posti.isEmpty ? '' : 'Va di solito: ${app.posti.join(', ')}. '}${app.stagione.isEmpty ? '' : 'Stagione armocromatica: ${app.stagione}.'}${app.freddo == 2 ? '' : app.freddo < 2 ? ' Soffre il freddo.' : ' Ha spesso caldo.'}${app.eta.isEmpty ? '' : ' Fascia d’età: ${app.eta}.'}${app.sesso.isEmpty || app.sesso == 'Altro' ? '' : ' Profilo: ${app.sesso.toLowerCase()}, rivolgiti di conseguenza.'} '
            'Componi un outfit SOLO con gli id del guardaroba: un vestito oppure un sopra e un sotto, più scarpe, eventuale capospalla e accessori. Sotto giacca o blazer serve sempre anche un sopra. '
            'Rispondi solo con JSON: {"testo":"...","nome":"nome breve","occasione":"una tra ${[...occasioni, ...app.occasioniSue].join(', ')}","dresscode":"una tra ${dresscode.join(', ')}","capi":["id"]}. Se la domanda non chiede un outfit lascia capi vuoto.\n'
            'Guardaroba (id|nome|tipo|dresscode; scegli capi del dresscode richiesto):\n${l.take(120).map((c) => '${c.id}|${c.nome}|${c.slot}|${c.dress.join('/')}').join('\n')}',
      },
      {'role': 'user', 'content': richiesta(domanda, storia)},
    ]);
    if (m == null || m['testo'] is! String) return null;
    return (m['testo'] as String, outfitDa(m));
  }

  static final _riusi = <String, Future<({String consiglio, List<Idea> idee})?>>{};

  /// Advice and reuse ideas for one garment. Only its name, category and how much it was worn are sent. Asked once per garment.
  static Future<({String consiglio, List<Idea> idee})?> riuso(Capo c) => _riusi['${c.id}|${c.nome}'] ??= () async {
        final r = riusoDa(await _json([
          {
            'role': 'user',
            'content': 'Sei Relook AI, esperta di riuso dei vestiti. Capo: ${c.nome} (${categorie[c.cat]}), stagioni: ${c.stag.join(', ')}; ${c.volte == 0 ? 'mai indossato' : 'indossato ${c.volte} volte'}, fermo da ${c.fermoGiorni} giorni. '
                'Rispondi in italiano, dando del tu, solo con JSON: {"consiglio":"massimo 2 frasi: se conviene tenerlo, venderlo, regalarlo, donarlo o trasformarlo, e perché proprio per questo capo","idee":[{"titolo":"massimo 4 parole","info":"tempo · difficoltà · materiali","passi":["...","...","..."]}]}. '
                'Esattamente 3 idee fai da te, realizzabili in casa e adatte al tipo, al tessuto e al colore di QUESTO capo, diverse tra loro: almeno una lo lascia indossabile. 3 passi per idea, massimo 14 parole ciascuno, con misure quando servono. Non inventare difetti, marca o tessuti che non conosci.',
          },
        ]));
        if (r == null) _riusi.remove('${c.id}|${c.nome}'); // try again next time
        return r;
      }();

  /// The past goes in as notes, not as chat turns: shown its old plain sentences, the model copies them and drops the JSON.
  static String richiesta(String domanda, List<List<String>> storia) {
    final io = [for (final x in storia) if (x[0] == 'io') x[1]], ai = [for (final x in storia) if (x[0] == 'ai') x[1]];
    return [
      if (io.isNotEmpty) 'Richieste precedenti: ${io.skip(io.length > 3 ? io.length - 3 : 0).join(' / ')}',
      if (io.isNotEmpty && ai.isNotEmpty) 'Ultima proposta, da non ripetere: ${ai.last}',
      'Nuova richiesta: $domanda',
      'Rispondi solo con il JSON.',
    ].join('\n');
  }

  /// Model output is untrusted: unknown ids, laundry and duplicate slots are dropped.
  static Outfit? outfitDa(Map m) {
    final visti = <String, Capo>{};
    for (final id in m['capi'] is List ? m['capi'] as List : const []) {
      final c = app.capo('$id');
      if (c != null && c.libero) visti.putIfAbsent(c.slot, () => c);
    }
    if (visti.containsKey('abito')) {
      visti.remove('sopra');
      visti.remove('sotto');
    }
    final String occ = occasioni.contains(m['occasione']) || app.occasioniSue.contains(m['occasione']) ? m['occasione'] : app.occ, dr = dresscode.contains(m['dresscode']) ? m['dresscode'] : app.stileMio;
    final serve = visti.containsKey('abito') ? const ['abito', 'scarpe'] : const ['sopra', 'sotto', 'scarpe'];
    final manca = [for (final s in serve) if (!visti.containsKey(s)) s];
    if (manca.length > 1) return null;
    if (manca.isNotEmpty) { // models forget the shirt under a blazer: the built-in rules pick that one piece
      final c = app.genera(occ, dr, con: [for (final c in visti.values) c.id])?.capi.map(app.capo).nonNulls.where((c) => c.slot == manca.first).firstOrNull;
      if (c == null) return null;
      visti[manca.first] = c;
    }
    final ids = [for (final c in visti.values) c.id];
    return Outfit(id: 'g${ids.join('-').hashCode.toRadixString(36)}', nome: m['nome'] is String && m['nome'] != '' ? m['nome'] : '$occ ${dr.toLowerCase()}', occ: occ, dress: dr, capi: ids, tag: [occ, dr]);
  }

  /// Colour season from a face photo. Called only after the user agreed to send that photo.
  static Future<Map?> armocromia(String img, Iterable<String> colori) async => _json([
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'Sei un consulente di armocromia. Guarda sottotono della pelle, occhi, capelli e contrasto, tenendo conto della luce della foto. Non dire altro della persona (né età, né origine, né identità). '
                'Rispondi solo con JSON: {"stagione":"una tra ${stagioni.join(', ')}","motivo":"massimo 2 frasi in italiano, dando del tu, su sottotono, occhi, capelli e contrasto","colori":["6 colori che la illuminano"],"evita":["3 colori da evitare vicino al viso"]}. '
                'Colori solo tra: ${colori.join(', ')}. Se nella foto non c’è un viso ben visibile scrivi {"stagione":"nessuna"}.'},
            {
              'type': 'image_url',
              'image_url': {'url': await js('small', [img, 640])},
            },
          ],
        },
      ]);

  /// Where photos may be cut out: only on Relook's own service and with garment photos switched on.
  static String get taglio => foto && attiva ? ritaglio : '';

  /// The cutout made straight, ironed and sharp. Empty = not available, keep the photo.
  static Future<String> stira(String img, String tipo, int cat, bool denim) async => taglio.isEmpty ? '' : js('stira', [img, tipo, cat, denim, ponte.$1, taglio]);

  /// Relook AI looks at the scanned garment next to the owned ones and says which are really alike. Null = no answer, use app.simili.
  static Future<List<(Capo, String)>?> simili(Capo n, String img) async {
    if (!foto || !attiva) return null;
    final l = app.candidati(n, visibile: haImmagine);
    if (l.isEmpty) return const [];
    try {
      final g = await js('griglia', [img, [for (final c in l) srcCapo(c)]]);
      return similiDa(await _json([
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'In alto, sopra la riga nera, c’è un capo NUOVO che una persona vorrebbe comprare. Sotto ci sono i capi numerati che ha già nell’armadio. Guarda le foto e trova quelli che sono davvero un doppione del NUOVO: stesso tipo di capo (un gilet non è una giacca, una gonna non è un pantalone, un piumino non è un blazer), taglio simile e colore simile. Se lo mettesse al posto del NUOVO, nessuno noterebbe quasi la differenza. Sii severo: spesso non ce n’è nessuno, e allora la lista è vuota. '
                'Solo JSON: {"nuovo":"tipo, taglio e colore del capo NUOVO","simili":[{"n":numero,"tipo":"tipo e colore di quel capo","voto":da 0 a 10}]}. Massimo 5, dal più simile.'},
            {
              'type': 'image_url',
              'image_url': {'url': g},
            },
          ],
        },
      ]), n, l);
    } catch (e) {
      debugPrint('simili: $e');
      return null;
    }
  }

  /// The whole photo, not the cutout: a bad cutout must not spoil the recognition too.
  static Future<Map?> riconosci(String img) async {
    if (!foto || !attiva) return null;
    return _json([
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'Sei l’assistente di un’app di guardaroba. Riconosci il capo principale della foto: se ce ne sono più di uno, quello più in evidenza al centro. Ignora sfondo e persone. Una mano, un braccio, un viso, un animale, un mobile o un altro oggetto non sono capi, e non conta la manica di chi mostra la mano. Solo JSON: {"nome":"nome breve in italiano, tipo + colore, per esempio Top giallo o Jeans chiari","tipo":"...","stagioni":["..."],"occasioni":["..."],"dresscode":["..."]}. I pantaloni di denim si chiamano Jeans. Metti tutte le stagioni, le occasioni e i dresscode adatti, almeno uno ciascuno. Tipo, uno solo tra: ${tipi.keys.join(', ')}; se il soggetto della foto non è un capo scrivi "nessuno". Stagioni: ${stagioni.join(', ')}. Occasioni: ${occasioni.join(', ')}. Dresscode: ${dresscode.join(', ')}.'},
          {
            'type': 'image_url',
            'image_url': {'url': await js('small', [img, 640])},
          },
        ],
      },
    ]);
  }
}

/// Answer about similar garments, cleaned: only the garments in the picture, once each, with a high mark. Null = nonsense.
/// The model is lenient on colour (navy and electric blue): one plainly different to the pixels is dropped.
List<(Capo, String)>? similiDa(Map? m, Capo n, List<Capo> l) {
  if (m?['simili'] is! List) return null;
  final v = <Capo, num>{};
  for (final x in m!['simili'] as List) {
    if (x is! Map) continue;
    final i = int.tryParse('${x['n']}') ?? 0, voto = num.tryParse('${x['voto']}') ?? 0;
    if (i < 1 || i > l.length || voto < 7 || distanzaLab(l[i - 1].hex, n.hex) > 30) continue;
    v.putIfAbsent(l[i - 1], () => voto);
  }
  final o = v.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in o.take(3)) (e.key, e.value >= 8 ? 'Molto simile' : 'Simile')];
}

/// Answer about the colour season, cleaned: only known seasons and colours the app can draw. Null = no face or nonsense.
({String stagione, String motivo, List<String> si, List<String> no})? armocromiaDa(Map? m, Iterable<String> noti) {
  final s = '${m?['stagione']}'.toLowerCase(), st = stagioni.where((x) => x.toLowerCase() == s).firstOrNull;
  if (m == null || st == null) return null;
  List<String> l(String k) => [for (final x in m[k] is List ? m[k] as List : const []) ...noti.where((n) => n.toLowerCase() == '$x'.toLowerCase())].toSet().toList();
  final si = l('colori');
  return (stagione: st, motivo: m['motivo'] is String ? m['motivo'] : '', si: si, no: [for (final x in l('evita')) if (!si.contains(x)) x]);
}

typedef Idea = (String titolo, String info, List<String> passi);

/// Reuse ideas, cleaned: an idea without a title or steps is dropped. Null = nothing usable.
({String consiglio, List<Idea> idee})? riusoDa(Map? m) {
  String s(Object? x) => x is String ? x.trim() : '';
  final idee = <Idea>[
    for (final x in m?['idee'] is List ? m!['idee'] as List : const [])
      if (x is Map && s(x['titolo']).isNotEmpty && x['passi'] is List)
        if ([for (final p in x['passi'] as List) if (s(p).isNotEmpty) s(p).replaceFirst(RegExp(r'^\d+[.)]\s*'), '')] case final p when p.isNotEmpty) (s(x['titolo']), s(x['info']), p.take(6).toList()),
  ];
  return idee.isEmpty ? null : (consiglio: s(m?['consiglio']), idee: idee.take(4).toList());
}

/// Free models often wrap JSON in prose or code fences.
Map? leggiJson(String s) {
  final a = s.indexOf('{'), b = s.lastIndexOf('}');
  if (a < 0 || b < a) return null;
  try {
    final v = jsonDecode(s.substring(a, b + 1));
    return v is Map ? v : null;
  } catch (_) {
    return null;
  }
}

/// What a person trying Relook now will get, from the usage of the bridge. `tutto`: every AI feature answers.
({bool tutto, String titolo, List<String> manca}) statoIa(Map d, bool attiva, bool foto) {
  int resto(String k) => (d[k]['tetto'] as int) - (d[k]['usati'] as int);
  if (!attiva) return (tutto: false, titolo: 'Senza AI: è spenta su questo dispositivo', manca: ['Si riaccende da Impostazioni e privacy.']);
  if (resto('crediti') <= 0) return (tutto: false, titolo: 'Senza AI fino al rinnovo', manca: ['Outfit, consigli e riconoscimento usano le regole sul dispositivo.', 'Le foto dei capi non vengono raddrizzate.']);
  final manca = [
    if (resto('richieste') <= 0) 'Richieste finite: outfit, consigli e riconoscimento usano le regole sul dispositivo.',
    if (!foto) 'Foto dei capi: spente su questo dispositivo.'
    else ...[
      if (resto('foto') <= 0 || resto('crediti') < (d['foto']['costo'] ?? 107)) 'Le foto dei capi non vengono raddrizzate e stirate.',
      if (resto('ritagli') <= 0) 'Il ritaglio si fa sul dispositivo, meno preciso.',
    ],
  ];
  return (tutto: manca.isEmpty, titolo: manca.isEmpty ? 'Tutto funziona con l’AI' : 'Funziona solo in parte', manca: manca);
}

/// AI usage of everybody, from the bridge. Totals only, so no password.
class UsoIa extends StatefulWidget {
  final Map? dati; // given by the tests
  const UsoIa({super.key, this.dati});
  @override
  State<UsoIa> createState() => _UsoIaState();
}

class _UsoIaState extends State<UsoIa> {
  late Map? d = widget.dati;
  bool errore = false, provo = false;
  String esito = '';

  /// One tiny real request: the credits are an estimate and do not see other projects on the same account.
  Future<void> _prova() async {
    setState(() {
      provo = true;
      esito = '';
    });
    try {
      await js('llm', [ponte.$1, ponte.$2, [{'role': 'user', 'content': 'Rispondi solo: ok'}]]);
      esito = 'L’AI ha risposto: funziona adesso.';
    } catch (e) {
      esito = '$e'.contains('429') ? 'L’AI non risponde: richieste finite per oggi, in tutto o su questa rete.' : 'L’AI non risponde: chi prova Relook ora usa le regole sul dispositivo.';
    }
    if (!mounted) return;
    setState(() => provo = false);
    _carica();
  }

  @override
  void initState() {
    super.initState();
    if (d == null) _carica();
  }

  Future<void> _carica() async {
    setState(() => errore = false);
    try {
      final m = leggiJson(await js('get', ['${Uri.parse(ponte.$1).origin}/uso']));
      if (![for (final k in ['crediti', 'richieste', 'foto', 'ritagli']) m?[k]].every((v) => v is Map && v['usati'] is int && v['tetto'] is int) || m!['giorni'] is! List) throw 'risposta non valida';
      if (mounted) setState(() => d = m);
    } catch (e) {
      debugPrint('uso: $e');
      if (mounted) setState(() => errore = d == null);
    }
  }

  static String _n(int n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  static int _resto(Map v) => (v['tetto'] as int) - (v['usati'] as int);

  Widget _barra(Map v, double h) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: ClipRRect(borderRadius: BorderRadius.circular(h), child: LinearProgressIndicator(value: v['usati'] / v['tetto'], minHeight: h, color: C.bordeaux, backgroundColor: C.bordeaux.withValues(alpha: .12))),
      );

  Widget _voce(String nome, Map v, String periodo, String nota) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Carta(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(nome, style: t(14, 600))), Text(_resto(v) > 0 ? '${_n(_resto(v))} rimaste' : 'Finite', style: t(14, 600))]),
            _barra(v, 7),
            Text('${_n(v['usati'])} usate su ${_n(v['tetto'])} $periodo. $nota', style: t(12, 400, C.testo)),
          ]),
        ),
      );

  Widget _settimana(List g) {
    final l = [for (final x in g) (giorno: DateTime.parse(x['giorno']), n: x['crediti'] as int)], alto = l.fold(1, (m, x) => x.n > m ? x.n : m);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Carta(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Crediti usati negli ultimi 7 giorni', style: t(14, 600)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, x) in l.indexed)
              Expanded(
                child: Column(children: [
                  if (x.n > 0) Text(_n(x.n), style: t(11, 500, C.testo)),
                  Container(margin: const EdgeInsets.symmetric(vertical: 4), width: 20, height: 2 + 84 * x.n / alto, decoration: BoxDecoration(color: C.bordeaux.withValues(alpha: x.n > 0 ? 1 : .15), borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))),
                  Text(i == l.length - 1 ? 'oggi' : const ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'][x.giorno.weekday - 1], style: t(11.5, 400, C.testo)),
                ]),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = d == null ? null : statoIa(d!, Ia.attiva, Ia.foto);
    final u = DateTime.now().toUtc(), r = DateTime.utc(u.year, u.month, u.day + 1).toLocal(), c = d?['crediti'] as Map?; // the quota renews at midnight UTC
    return Pagina(titolo: 'Relook AI', bar: false, children: [
      if (errore) ...[
        Padding(padding: const EdgeInsets.all(20), child: Text('Utilizzo non disponibile in questo momento.', textAlign: TextAlign.center, style: t(14))),
        Btn('Riprova', icon: L.rotateCcw, onTap: _carica),
      ] else if (c == null)
        Padding(padding: const EdgeInsets.all(20), child: Text('Carico l’utilizzo di oggi…', textAlign: TextAlign.center, style: t(14)))
      else ...[
        Carta(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(st!.tutto ? L.check : L.info, color: C.bordeaux, size: 22), const SizedBox(width: 10), Expanded(child: Text(st.titolo, style: t(17, 700)))]),
            for (final x in st.manca) Padding(padding: const EdgeInsets.only(top: 6), child: Text(x, style: t(13))),
            const SizedBox(height: 12),
            Btn(provo ? 'Provo…' : 'Prova l’AI adesso', icon: L.sparkles, onTap: provo ? null : _prova),
            if (esito.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(esito, style: t(13, 600))),
          ]),
        ),
        const SizedBox(height: 12),
        Carta(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_n(_resto(c)), style: t(48, 700).copyWith(height: 1.1)),
            Text(_resto(c) > 0 ? 'crediti rimasti oggi su ${_n(c['tetto'])}' : 'Crediti finiti: fino al rinnovo Relook usa le regole sul dispositivo.', style: t(14, 600)),
            _barra(c, 11),
            Text('${_n(c['usati'])} usati da tutti. Si rinnovano alle ${'${r.hour}'.padLeft(2, '0')}:${'${r.minute}'.padLeft(2, '0')}.', style: t(12.5, 400, C.testo)),
          ]),
        ),
        _voce('Riconoscimento, outfit e consigli', d!['richieste'], 'oggi', 'Massimo 150 per rete.'),
        _voce('Foto raddrizzate e stirate', d!['foto'], 'oggi', 'Massimo 25 per rete, circa ${d!['foto']['costo'] ?? 107} crediti l’una.'),
        _voce('Foto ritagliate dallo sfondo', d!['ritagli'], 'questo mese', 'Non consumano crediti.'),
        _settimana(d!['giorni']),
        Padding(padding: const EdgeInsets.all(12), child: Text('Crediti stimati, solo di Relook: altri progetti sullo stesso account usano la stessa quota.', textAlign: TextAlign.center, style: t(12, 400, C.testo))),
      ],
    ]);
  }
}
