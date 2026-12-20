// End-to-end sealing for songs sent through the relay (Node's built-in crypto, nothing to install).
// The filer on Ed's computer makes an X25519 key pair at pairing and keeps the private key on that computer. A sender
// seals each file for that public key: a fresh X25519 key per file, HKDF-SHA256, AES-256-GCM. The file's metadata
// (album, track, file name, SHA-256) is the GCM additional data, so neither the relay nor anyone in between can read
// the song or change where it is filed without the computer refusing it.
import { generateKeyPairSync, createPublicKey, createPrivateKey, diffieHellman, hkdfSync, randomBytes, createCipheriv, createDecipheriv, createHash } from "node:crypto";

export const ALG = "x25519-hkdf-sha256-aes-256-gcm";
const INFO = Buffer.from("flowsmith-relay-v1");

const pubFromRaw = (b64) => createPublicKey({ key: { kty: "OKP", crv: "X25519", x: b64 }, format: "jwk" });
const rawOfPub = (key) => key.export({ format: "jwk" }).x;

/** A new key pair for this computer: publicKey (base64url, sent at pairing) and privateKey (PEM, kept here only). */
export function newDeviceKeys() {
  const { publicKey, privateKey } = generateKeyPairSync("x25519");
  return { publicKey: rawOfPub(publicKey), privateKey: privateKey.export({ format: "pem", type: "pkcs8" }) };
}

/** The metadata exactly as both sides hash it (sorted keys). */
export function canonical(meta) {
  const sort = (v) => (Array.isArray(v) ? v.map(sort) : v && typeof v === "object" ? Object.fromEntries(Object.keys(v).sort().map((k) => [k, sort(v[k])])) : v);
  return Buffer.from(JSON.stringify(sort(meta)));
}
const keyFor = (shared, epk, devicePub) => Buffer.from(hkdfSync("sha256", shared, Buffer.concat([Buffer.from(epk), Buffer.from(devicePub)]), INFO, 32));

/** Seal bytes for a device. meta must include sha256 of the plain bytes (the computer checks it after opening). */
export function seal(plain, devicePublicKey, meta) {
  const eph = generateKeyPairSync("x25519");
  const epk = rawOfPub(eph.publicKey);
  const shared = diffieHellman({ privateKey: eph.privateKey, publicKey: pubFromRaw(devicePublicKey) });
  const key = keyFor(shared, epk, devicePublicKey);
  const iv = randomBytes(12);
  const c = createCipheriv("aes-256-gcm", key, iv);
  c.setAAD(canonical(meta));
  const data = Buffer.concat([c.update(plain), c.final()]);
  return { enc: { alg: ALG, epk, iv: iv.toString("base64url"), tag: c.getAuthTag().toString("base64url") }, data };
}

/** Open a sealed file with this computer's private key; throws if the bytes or the metadata were changed. */
export function open(data, enc, meta, privateKeyPem, devicePublicKey) {
  if (enc?.alg !== ALG) throw new Error(`unknown seal ${enc?.alg}`);
  const priv = createPrivateKey(privateKeyPem);
  const pub = devicePublicKey || rawOfPub(createPublicKey(priv));
  const shared = diffieHellman({ privateKey: priv, publicKey: pubFromRaw(enc.epk) });
  const d = createDecipheriv("aes-256-gcm", keyFor(shared, enc.epk, pub), Buffer.from(enc.iv, "base64url"));
  d.setAAD(canonical(meta));
  d.setAuthTag(Buffer.from(enc.tag, "base64url"));
  const plain = Buffer.concat([d.update(data), d.final()]);
  if (meta.sha256 && createHash("sha256").update(plain).digest("hex") !== meta.sha256) throw new Error("the file doesn't match its fingerprint");
  return plain;
}
export const sha256 = (buf) => createHash("sha256").update(buf).digest("hex");
