# Seelenzeit testen (vor dem Go-Live)

Drei Wege, die Plattform mit fiktiven Testdaten zu starten, aufzurufen und sich anzumelden.

## Testzugänge (nach `pnpm db:seed`, alle Daten fiktiv)

Passwort für alle: `seelenzeit-dev-123`

| Konto | Rolle | Gut zum Testen von |
|---|---|---|
| `kundin@example.test` | Kundin | Meine Kurse (aktiv + abgelaufen), Lektionen, PDFs, Profil, Datenauskunft |
| `kunde.ch@example.test` | Kunde (Schweiz) | großer Kurs mit zeitgesteuerter Modulfreischaltung (Drip) |
| `neu@example.test` | Redaktion, ohne 2FA | Einrichtung der Zwei-Faktor-Anmeldung beim ersten Adminbesuch |
| `admin@example.test` | Admin | gesamter Adminbereich; 2FA-Code mit `pnpm dev:totp admin` |

Weitere Mitarbeiterrollen: `support@`, `redaktion@`, `buchhaltung@`, `freigabe@example.test`
(2FA-Code: `pnpm dev:totp support|editor|accounting|report_approver`).

Mails (Anmeldelinks, Passwort, Newsletter-Bestätigung) werden lokal nicht verschickt, sondern im
Server-Log ausgegeben.

---

## Weg A – Im Chat auf deinem eigenen Computer (empfohlen)

Claude arbeitet dabei direkt auf deinem Rechner; du öffnest die Seite in deinem eigenen Browser
unter http://localhost:3000.

1. Einmalig installieren: **Node.js 22** (nodejs.org), **pnpm** (`npm install -g pnpm`) und
   **Docker Desktop** (docker.com).
2. Repository auf den Rechner holen: `git clone https://github.com/TobiasLintl/Steffi-Koller.git`
3. In der **Claude-Desktop-App** unter *Einstellungen → Claude Code → Remote Control* den Ordner
   `Steffi-Koller` freigeben (oder die Sitzung direkt in der Desktop-App auf diesem Ordner starten).
4. In einem neuen Chat schreiben:
   > Starte die Seelenzeit-Seite lokal mit Testdaten (siehe docs/TESTEN.md, Weg A) und sag mir, wie ich mich anmelde.

   Claude führt dann aus:
   ```bash
   pnpm install && cp -n .env.example .env
   pnpm db:up && pnpm db:migrate && pnpm db:seed
   pnpm build && pnpm start
   ```
5. Im Browser http://localhost:3000/anmelden öffnen und mit einem Testzugang anmelden.

Anmeldelinks aus Mails zeigt dir Claude aus dem Server-Log; den Admin-2FA-Code liefert
`pnpm dev:totp admin`.

## Weg B – Staging-Server mit eigener Adresse

Für echte Testkäufe (CopeCart), echte Mails (Brevo) und Videos (Bunny), und damit auch andere
Personen testen können: kleiner Hetzner-Server unter `staging.seelenzeit.de` mit Passwortschutz.
Einrichtung: [`docs/BETRIEB.md`](BETRIEB.md) §5.3. Danach in einem Chat:
> Richte mit mir den Staging-Server nach docs/BETRIEB.md §5.3 ein.

## Weg C – Test-Link aus einer Claude-Cloud-Sitzung

`pnpm test:link` (Skript `scripts/test-link.sh`) startet Datenbank, Testdaten und Seite und erzeugt
einen temporären öffentlichen Link über einen Cloudflare-Tunnel.

> **Einschränkung:** In Claude-Code-Cloud-Sitzungen läuft der gesamte Internetverkehr über einen
> HTTPS-Proxy; direkte Verbindungen und DNS-Auflösung gibt es nicht. Der Tunnel braucht aber eine
> direkte Verbindung zu Cloudflare (Port 7844) und funktioniert dort deshalb **nicht** – auch nicht,
> wenn `trycloudflare.com` im Netzwerk freigegeben ist (Test am 18.12.2026: „lookup
> api.trycloudflare.com … no such host“). Das Skript funktioniert auf jedem normalen Linux-Rechner
> oder Server mit Internetzugang (Node 22, pnpm, PostgreSQL 16).

Stoppen: `./scripts/test-link.sh stop`
