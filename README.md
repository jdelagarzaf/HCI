# Relook · sorgente del prototipo

Questo ramo (`sorgente`) è il codice da modificare. La cartella `relook/` del ramo `web` è solo il risultato compilato: non si modifica a mano, viene sovrascritta a ogni pubblicazione.

- `app/` Flutter: l'app vera, telefoni e PWA. Pagine in `app/lib/`: `home.dart` Oggi, `guardaroba.dart`, `shopping.dart`, `aggiungi.dart` scansione, `profilo.dart`, `onboarding.dart` registrazione, `data.dart` dati, `ui.dart` colori e componenti. Fotocamera e riconoscimento in `app/web/relook.js`.
- `shell/` Vite + Three.js: iPhone simulato e casa 3D, solo da computer.

## Una volta sola
Servono Flutter 3.41.9 (stable) e Node 22 o più recente.

    git clone --single-branch -b sorgente https://github.com/jdelagarzaf/HCI.git relook-sorgente
    cd relook-sorgente
    (cd app && flutter pub get)
    (cd shell && npm ci)

## Modificare
1. `git pull` prima di iniziare.
2. Provare: `cd app && flutter run -d chrome` (solo l'app).
3. Controllare: `cd app && flutter analyze && flutter test`.
4. `git commit` e `git push`: il sorgente è condiviso, il sito non cambia ancora.
5. `./pubblica.sh`: rifà i test, compila e aggiorna il sito (solo la cartella `relook/` del ramo `web`).

## AI
Funziona subito, senza chiavi e senza computer acceso: l'app parla con `https://relook-ai.pages.dev`, il ponte in `ponte/_worker.js` (Cloudflare Pages + Workers AI, piano gratuito, modello Gemma 4).
- Limiti al giorno: 450 richieste in tutto, 150 per rete. Finite quelle, l'app usa le regole sul dispositivo.
- `/v1/stira` raddrizza e stira la foto di un capo (FLUX.2 klein 4B): 40 al giorno in tutto, 25 per rete, perché ogni foto usa circa 110 dei 10.000 neuroni gratuiti divisi con il riconoscimento. Finite quelle resta il ritaglio originale.
- Uso e crediti rimasti oggi: https://relook-ai.pages.dev (`ponte/index.html`), con password; gli stessi totali sono anche nell'app, senza password, in Profilo › Relook AI (quindi `/uso` è pubblico). La password è il segreto `PASSWORD` del progetto Pages, mai nel repo: si cambia con `npx wrangler pages secret put PASSWORD --project-name relook-ai` e poi ripubblicando il ponte. Mostra solo totali, contati dal ponte: altri progetti sullo stesso account non si vedono.
- Risponde solo al sito e a `localhost`. Per un altro indirizzo va aggiunto in `ORIGINI`.
- Prova: `node ponte/prova.mjs`. Lo pubblica solo chi ha l'account Cloudflare: `npx wrangler pages deploy ponte --project-name relook-ai --branch main`.

### Ritaglio dei capi
`ritaglio/worker.js` toglie lo sfondo con Cloudflare Images (modello BiRefNet, piano gratuito: 5.000 foto al mese, poi nessun addebito). È un Worker a parte perché Pages non ha Images.
1. Chi ha l'account Cloudflare: `cd ritaglio && npx wrangler deploy`.
2. Provarlo: `node ritaglio/prova.mjs https://relook-ritaglio.NOME.workers.dev foto.jpg`.
3. Mettere l'indirizzo in `const ritaglio` di `app/lib/ia.dart` e ripubblicare.

Finché l'indirizzo è vuoto, o se il servizio non risponde, il ritaglio si fa sul dispositivo. La scansione multipla usa sempre quello.

Si spegne da Profilo › Impostazioni e privacy. Mai mettere una chiave nel codice: il repo è pubblico.

## Limiti noti
- Capi simili: Relook AI confronta la foto del capo con quelle dell'armadio (una richiesta, al massimo 20 capi già scelti per tipo e colore). Se è spenta o non risponde, decidono tipo e colore sul dispositivo.
- Incolla un link: va bene la pagina del capo o la sua foto, ma solo se il negozio si lascia leggere da altri siti (di solito quelli su Shopify). Zara, H&M e Zalando no: serve uno screenshot.
- Account locale: nessun server, la password non viene salvata.
- Shopping: prodotti veri dai cataloghi pubblici dei negozi, letti il 29/12/2026. Foto caricate dai loro siti; prezzi e link possono scadere. Per un lancio reale servono i feed di affiliazione e il permesso dei negozi.
- Scansione multipla: massimo 8 capi ben separati. Con un capo solo conviene "Uno alla volta".
- Le notifiche arrivano solo ad app aperta.
- Nel 3D i vestiti sono modelli indossabili (`shell/strumenti/capi3d.py` li rigenera in `shell/public/models/capi_*.glb`); le scarpe cambiano solo colore, cappelli e borse non ci sono.
