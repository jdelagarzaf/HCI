import 'dart:convert';
import 'package:flutter/material.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'ui.dart';

/// Garment types the photo model may answer with -> category and preset. Anything else is ignored.
const tipi = {'giacca': (0, 'jacket'), 'cappotto': (0, 'coat'), 'pantaloni': (1, 'pants'), 'gonna': (1, 'skirt'), 't-shirt': (2, 'tee'), 'maglione': (3, 'tee'), 'felpa': (3, 'hoodie'), 'scarpe': (4, 'shoes'), 'borsa': (5, 'bag'), 'cappello': (5, 'hat'), 'abito': (6, 'dress'), 'camicia': (7, 'shirt')};

/// True while testing on the Mac: ponte_ia.py then holds the NVIDIA key, the app only knows its address.
final locale = const ['localhost', '127.0.0.1'].contains(Uri.base.host);

const _ponte = ('http://127.0.0.1:8124/v1', 'ponte-locale');

/// OpenRouter (free models) or any OpenAI-compatible server such as FreeLLMAPI. Everything has a local fallback, so null simply means "use the built-in rules".
class Ia {
  static const _k = 'relook.ia'; // kept apart from the wardrobe save: it holds the key
  static String url = '', key = '';
  static bool foto = false;
  static void load() {
    try {
      final m = jsonDecode(lsGet(_k) ?? '{}');
      url = m['url'] ?? (locale ? _ponte.$1 : ''); // on the Mac it works at once; after "Scollega" the saved value is empty, not missing
      key = m['key'] ?? (locale ? _ponte.$2 : '');
      foto = m['foto'] ?? false;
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
    final l = [for (final c in app.attivi) if (!c.lavare) c]..sort((a, b) => (b.casa == app.casa ? 1 : 0) - (a.casa == app.casa ? 1 : 0));
    final m = await _json([
      {
        'role': 'system',
        'content': 'Sei Relook AI, assistente di stile. Rispondi in italiano, massimo 2 frasi, senza emoji. ${app.meteo.noto ? 'Meteo: ${app.meteo.breve}, probabilità di pioggia ${app.meteo.pioggiaOggi}%.' : 'Meteo sconosciuto: non nominarlo.'} Colori amati: ${app.colori.join(', ')}. Stagione armocromatica: ${app.stagione}.${app.eta.isEmpty ? '' : ' Fascia d’età: ${app.eta}.'} '
            'Componi un outfit SOLO con gli id del guardaroba: un vestito oppure un sopra e un sotto, più scarpe, eventuale capospalla e accessori. '
            'Rispondi solo con JSON: {"testo":"...","nome":"nome breve","occasione":"una tra ${occasioni.join(', ')}","dresscode":"una tra ${dresscode.join(', ')}","capi":["id"]}. Se la domanda non chiede un outfit lascia capi vuoto.\n'
            'Guardaroba (id|nome|tipo):\n${l.take(120).map((c) => '${c.id}|${c.nome}|${c.slot}').join('\n')}',
      },
      {'role': 'user', 'content': richiesta(domanda, storia)},
    ]);
    if (m == null || m['testo'] is! String) return null;
    return (m['testo'] as String, outfitDa(m));
  }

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
      if (c != null && !c.lavare && !c.deposito) visti.putIfAbsent(c.slot, () => c);
    }
    if (visti.containsKey('abito')) {
      visti.remove('sopra');
      visti.remove('sotto');
    }
    if (!visti.containsKey('scarpe') || !(visti.containsKey('abito') || (visti.containsKey('sopra') && visti.containsKey('sotto')))) return null;
    final String occ = occasioni.contains(m['occasione']) ? m['occasione'] : app.occ, dr = dresscode.contains(m['dresscode']) ? m['dresscode'] : 'Casual';
    final ids = [for (final c in visti.values) c.id];
    return Outfit(id: 'g${ids.join('-').hashCode.toRadixString(36)}', nome: m['nome'] is String && m['nome'] != '' ? m['nome'] : '$occ ${dr.toLowerCase()}', occ: occ, dress: dr, capi: ids, tag: [occ, dr]);
  }

  static Future<Map?> riconosci(String img) async {
    if (!foto || !attiva) return null;
    return _json([
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'Descrivi il capo di abbigliamento. Solo JSON: {"nome":"nome breve in italiano con colore","tipo":"...","stagioni":["..."],"occasioni":["..."],"dresscode":["..."]}. Tipo, uno solo tra: ${tipi.keys.join(', ')}; se nella foto non c’è un capo scrivi "nessuno". Stagioni: ${stagioni.join(', ')}. Occasioni: ${occasioni.join(', ')}. Dresscode: ${dresscode.join(', ')}.'},
          {
            'type': 'image_url',
            'image_url': {'url': await js('small', [img, 512])},
          },
        ],
      },
    ]);
  }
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
  final u = TextEditingController(text: Ia.url.isNotEmpty ? Ia.url : locale ? _ponte.$1 : 'https://openrouter.ai/api/v1'), k = TextEditingController(text: Ia.key.isEmpty && locale ? _ponte.$2 : Ia.key);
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
        sotto: locale ? 'Sul Mac usa NVIDIA attraverso ponte_ia.py, che deve restare acceso. “Verifica e collega” controlla che risponda.' : 'Crea una chiave gratuita su openrouter.ai/keys e incollala qui. Senza, Relook usa le regole sul dispositivo.',
        bar: false,
        fondo: Column(children: [
          Btn(prova ? 'Verifico…' : 'Verifica e collega', icon: L.sparkles, onTap: prova ? null : _salva),
          if (Ia.attiva)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Btn('Scollega', tono: Tono.vuoto, onTap: () {
                Ia.set('', '', false);
                app.save();
                indietro();
                toast('Relook AI scollegata');
              }),
            ),
        ]),
        children: [
          etichetta('SERVIZIO (OpenRouter o server compatibile)'),
          Campo(u, 'https://…/v1', icon: L.link, tipo: TextInputType.url),
          etichetta('CHIAVE'),
          Campo(k, 'sk-or-…', icon: L.lock, pwd: true),
          const SizedBox(height: 14),
          Carta(
            onTap: () => setState(() => foto = !foto),
            child: Row(children: [
              Spunta(foto),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Usala anche per le foto dei capi', style: t(14, 600)), Text('Le foto ritagliate vengono inviate al servizio AI. I modelli gratuiti possono conservarle.', style: t(12, 400, C.testo))])),
            ]),
          ),
          if (esito.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(esito, textAlign: TextAlign.center, style: t(13, 600, C.bordeaux))),
          Padding(padding: const EdgeInsets.all(8), child: Text('La chiave resta solo su questo dispositivo. Le richieste e i nomi dei capi vengono inviati al servizio AI.', textAlign: TextAlign.center, style: t(12, 400, C.testo))),
        ],
      );
}
