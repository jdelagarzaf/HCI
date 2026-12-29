import 'dart:convert';
import 'package:flutter/material.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'ui.dart';

/// Garment types the photo model may answer with -> category and preset. Anything else is ignored.
const tipi = {'giacca': (0, 'jacket'), 'cappotto': (0, 'coat'), 'pantaloni': (1, 'pants'), 'gonna': (1, 'skirt'), 't-shirt': (2, 'tee'), 'maglione': (3, 'tee'), 'felpa': (3, 'hoodie'), 'scarpe': (4, 'shoes'), 'borsa': (5, 'bag'), 'cappello': (5, 'hat'), 'abito': (6, 'dress'), 'camicia': (7, 'shirt')};

/// Relook's own bridge (ponte/_worker.js), always on. It needs no key: the second value only fills the field.
const ponte = ('https://relook-ai.pages.dev/v1', 'relook');

/// Address of ritaglio/worker.js once deployed (https://relook-ritaglio.NAME.workers.dev). Empty: cutouts are made on the device.
const ritaglio = 'https://relook-ritaglio.ruggi180405.workers.dev';

/// Relook's bridge, OpenRouter or any OpenAI-compatible server. Everything has a local fallback, so null simply means "use the built-in rules".
class Ia {
  static const _k = 'relook.ia'; // kept apart from the wardrobe save: it holds the key
  static String url = '', key = '';
  static bool foto = true; // garment photos too, unless switched off in Relook AI
  static void load() {
    try {
      final m = jsonDecode(lsGet(_k) ?? '{}');
      final nuovo = m['url'] == null || '${m['url']}'.contains(':8124'); // never set, or the old bridge on the Mac; after "Scollega" it is empty, not missing
      url = nuovo ? ponte.$1 : m['url'];
      key = nuovo ? ponte.$2 : m['key'] ?? '';
      foto = nuovo || (m['foto'] ?? true);
    } catch (_) {}
  }

  static void set(String u, String k, bool f) {
    url = u;
    key = k;
    foto = f;
    lsSet(_k, jsonEncode({'url': u, 'key': k, 'foto': f}));
  }

  static bool get attiva => url.isNotEmpty && key.isNotEmpty;

  static Future<Map?> _json(List messages) async {
    if (!attiva) return null;
    try {
      return leggiJson(await js('llm', [url, key, messages]));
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
  static String get taglio => foto && url == ponte.$1 ? ritaglio : '';

  /// The cutout made straight, ironed and sharp. Empty = not available, keep the photo.
  static Future<String> stira(String img, String tipo, int cat, bool denim) async => taglio.isEmpty ? '' : js('stira', [img, tipo, cat, denim, url, taglio]);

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

class ImpostaIa extends StatefulWidget {
  const ImpostaIa({super.key});
  @override
  State<ImpostaIa> createState() => _ImpostaIaState();
}

class _ImpostaIaState extends State<ImpostaIa> {
  final u = TextEditingController(text: Ia.attiva ? Ia.url : ponte.$1), k = TextEditingController(text: Ia.attiva ? Ia.key : ponte.$2);
  bool foto = Ia.foto, prova = false;
  String esito = '';

  Future<void> _salva() async {
    var url = u.text.trim().replaceAll(RegExp(r'/+$'), '');
    final p = Uri.tryParse(url);
    final loc = p != null && ['localhost', '127.0.0.1'].contains(p.host);
    if (p == null || p.host.isEmpty || !(p.scheme == 'https' || (p.scheme == 'http' && loc))) return setState(() => esito = 'Serve un indirizzo https (http solo per localhost).');
    if (!url.endsWith('/v1')) url += '/v1';
    if (k.text.trim().isEmpty) return setState(() => esito = 'Manca la chiave.');
    setState(() {
      prova = true;
      esito = '';
    });
    try {
      await js('llm', [
        url,
        k.text.trim(),
        [
          {'role': 'user', 'content': 'Rispondi solo: ok'},
        ],
      ]);
      Ia.set(url, k.text.trim(), foto);
      app.save();
      if (mounted) indietro();
      toast('Relook AI collegata', icon: L.sparkles);
    } catch (e) {
      final s = '$e';
      if (mounted) {
        setState(() {
          prova = false;
          esito = s.contains('401') || s.contains('403') ? 'Chiave rifiutata dal server.' : s.contains('429') ? 'Troppe richieste ai modelli gratuiti: riprova tra poco.' : s.contains('HTTP') ? 'Il servizio AI risponde con un errore: riprova tra poco.' : 'Servizio AI non raggiungibile. Controlla la connessione e l’indirizzo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Relook AI',
        sotto: 'Già pronta e gratuita, senza chiave. Finite le richieste del giorno, o se la scolleghi, Relook usa le regole sul dispositivo.',
        bar: false,
        fondo: Column(children: [
          Btn(prova ? 'Verifico…' : 'Verifica e collega', icon: L.sparkles, onTap: prova ? null : _salva),
          if (Ia.attiva)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Btn('Scollega', tono: Tono.vuoto, onTap: () {
                Ia.set('', '', true);
                app.save();
                indietro();
                toast('Relook AI scollegata');
              }),
            ),
        ]),
        children: [
          etichetta('SERVIZIO (Relook, OpenRouter o server compatibile)'),
          Campo(u, 'https://…/v1', icon: L.link, tipo: TextInputType.url),
          etichetta('CHIAVE'),
          Campo(k, 'sk-or-…', icon: L.lock, pwd: true),
          const SizedBox(height: 14),
          Carta(
            onTap: () => setState(() => foto = !foto),
            child: Row(children: [
              Spunta(foto),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Usala anche per le foto dei capi', style: t(14, 600)), Text('Più preciso. Le foto che scansioni vengono inviate intere al servizio AI, sfondo compreso: se preferisci tenerle qui, spegnilo.', style: t(12, 400, C.testo))])),
            ]),
          ),
          if (esito.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(esito, textAlign: TextAlign.center, style: t(13, 600, C.bordeaux))),
          Padding(padding: const EdgeInsets.all(8), child: Text('Quando scrivi a Relook AI, la richiesta, i nomi dei capi e la fascia d’età vengono inviati al servizio (quello di Relook gira su Cloudflare e non le salva). Altri servizi gratuiti possono conservare i dati. Una tua eventuale chiave resta su questo dispositivo.', textAlign: TextAlign.center, style: t(12, 400, C.testo))),
        ],
      );
}
