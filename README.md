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
Profilo › Relook AI: ognuno incolla la propria chiave di openrouter.ai (modello `openrouter/free`) o l'indirizzo di un server compatibile. Mai mettere una chiave nel codice: il repo è pubblico. Senza chiave funzionano le regole sul dispositivo.

NVIDIA non accetta richieste dal browser: `python3 ponte_ia.py` fa da ponte, solo su questo computer. Legge la chiave da `~/.config/relook/nvidia.env` (`NVIDIA_API_KEY=...`) e risponde solo all'app aperta su `localhost:8123`.

## Limiti noti
- Account locale: nessun server, la password non viene salvata.
- Shopping: prodotti veri dai cataloghi pubblici dei negozi, letti il 29/12/2026. Foto caricate dai loro siti; prezzi e link possono scadere. Per un lancio reale servono i feed di affiliazione e il permesso dei negozi.
- Scansione multipla: massimo 8 capi ben separati. Con un capo solo conviene "Uno alla volta".
- Le notifiche arrivano solo ad app aperta.
- Nel 3D i vestiti sono modelli indossabili (`shell/strumenti/capi3d.py` li rigenera in `shell/public/models/capi_*.glb`); le scarpe cambiano solo colore, cappelli e borse non ci sono.
