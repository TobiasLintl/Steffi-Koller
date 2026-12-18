// Prints the current 2FA code of a seeded test account (development data only).
//   node scripts/dev-totp.mjs [admin|support|editor|accounting|report_approver]
import { createHmac } from "node:crypto";

const SECRETS = {
  admin: "seelenzeit-dev-totp-secret-00001",
  support: "seelenzeit-dev-totp-secret-00002",
  editor: "seelenzeit-dev-totp-secret-00003",
  accounting: "seelenzeit-dev-totp-secret-00004",
  report_approver: "seelenzeit-dev-totp-secret-00005",
};
const role = process.argv[2] ?? "admin";
const secret = SECRETS[role];
if (!secret) {
  console.error(`Unknown role. Use one of: ${Object.keys(SECRETS).join(", ")}`);
  process.exit(1);
}
const counter = Buffer.alloc(8);
counter.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30_000)));
const hmac = createHmac("sha1", Buffer.from(secret, "utf8")).update(counter).digest();
const offset = hmac[hmac.length - 1] & 0xf;
const code = String((hmac.readUInt32BE(offset) & 0x7fffffff) % 1_000_000).padStart(6, "0");
const left = 30 - (Math.floor(Date.now() / 1000) % 30);
console.log(`${code}  (noch ${left} s gültig)`);
