// Coach API keys at rest: AES-256-GCM under a key derived (HKDF-SHA256) from BETTER_AUTH_SECRET. Stored as
// iv (12 bytes) | tag (16 bytes) | ciphertext. Rotating the secret makes stored keys unreadable: the coach then asks
// the user to add their key again (docs/setup.md). Google OAuth tokens use the same scheme under their own HKDF
// label (`pulse:google-token`), so a blob sealed for one use never opens as the other.
import { createCipheriv, createDecipheriv, hkdfSync, randomBytes } from "node:crypto";

const dataKey = (secret: string, info: string) => Buffer.from(hkdfSync("sha256", secret, "", info, 32));

export function encryptKey(plain: string, secret: string, info = "pulse:coach-key"): Buffer {
  const iv = randomBytes(12);
  const c = createCipheriv("aes-256-gcm", dataKey(secret, info), iv);
  const body = Buffer.concat([c.update(plain, "utf8"), c.final()]);
  return Buffer.concat([iv, c.getAuthTag(), body]);
}

/** The key, or null when the blob was tampered with or sealed under another secret or label. */
export function decryptKey(blob: Buffer, secret: string, info = "pulse:coach-key"): string | null {
  try {
    const d = createDecipheriv("aes-256-gcm", dataKey(secret, info), blob.subarray(0, 12));
    d.setAuthTag(blob.subarray(12, 28));
    return Buffer.concat([d.update(blob.subarray(28)), d.final()]).toString("utf8");
  } catch {
    return null;
  }
}
