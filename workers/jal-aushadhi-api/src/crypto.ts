// Web Crypto helpers for tokens, peppered PBKDF2 passwords, recovery codes, and JWT access tokens.

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export function base64UrlEncode(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i += 1) {
    binary += String.fromCharCode(bytes[i]!);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

export function base64UrlDecode(input: string): Uint8Array {
  const normalized = input.replace(/-/g, "+").replace(/_/g, "/");
  const pad = normalized.length % 4 === 0 ? "" : "=".repeat(4 - (normalized.length % 4));
  const binary = atob(normalized + pad);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

export function toHex(bytes: Uint8Array): string {
  let out = "";
  for (let i = 0; i < bytes.length; i += 1) {
    out += bytes[i]!.toString(16).padStart(2, "0");
  }
  return out;
}

export function fromHex(hex: string): Uint8Array {
  const bytes = new Uint8Array(hex.length / 2);
  for (let i = 0; i < bytes.length; i += 1) {
    bytes[i] = Number.parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

export function randomToken(byteLength = 32): string {
  const bytes = new Uint8Array(byteLength);
  crypto.getRandomValues(bytes);
  return base64UrlEncode(bytes);
}

const INVITE_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

function randomAlphabetChars(length: number): string[] {
  const out: string[] = [];
  const buf = new Uint8Array(1);
  const maxUnbiased = Math.floor(256 / INVITE_ALPHABET.length) * INVITE_ALPHABET.length;
  while (out.length < length) {
    crypto.getRandomValues(buf);
    const byte = buf[0]!;
    if (byte < maxUnbiased) {
      out.push(INVITE_ALPHABET[byte % INVITE_ALPHABET.length]!);
    }
  }
  return out;
}

export function randomInviteCode(length = 8): string {
  const out = randomAlphabetChars(length);
  return `${out.slice(0, 4).join("")}-${out.slice(4).join("")}`;
}

export function normalizeInviteCode(raw: string): string {
  return raw.replace(/[^a-zA-Z0-9]/g, "").toUpperCase();
}

export function randomRecoveryCode(): string {
  const out = randomAlphabetChars(16);
  return [
    out.slice(0, 4).join(""),
    out.slice(4, 8).join(""),
    out.slice(8, 12).join(""),
    out.slice(12, 16).join(""),
  ].join("-");
}

export function normalizeRecoveryCode(raw: string): string {
  return raw.replace(/[^a-zA-Z0-9]/g, "").toUpperCase();
}

export async function hashPassword(
  pepper: string,
  password: string,
  existingSaltHex?: string,
  iterations = 100_000,
): Promise<{ hashHex: string; saltHex: string; iterations: number }> {
  const saltBytes = existingSaltHex
    ? fromHex(existingSaltHex)
    : crypto.getRandomValues(new Uint8Array(16));
  const pepperKey = await crypto.subtle.importKey(
    "raw",
    encoder.encode(pepper),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const peppered = await crypto.subtle.sign("HMAC", pepperKey, encoder.encode(password));
  const baseKey = await crypto.subtle.importKey("raw", peppered, "PBKDF2", false, ["deriveBits"]);
  const derived = await crypto.subtle.deriveBits(
    {
      name: "PBKDF2",
      salt: saltBytes,
      iterations,
      hash: "SHA-256",
    },
    baseKey,
    256,
  );
  return {
    hashHex: toHex(new Uint8Array(derived)),
    saltHex: existingSaltHex ?? toHex(saltBytes),
    iterations,
  };
}

export async function verifyPassword(
  pepper: string,
  password: string,
  expectedHashHex: string,
  saltHex: string,
  iterations: number,
): Promise<boolean> {
  if (!expectedHashHex || !saltHex || iterations <= 0) return false;
  const computed = await hashPassword(pepper, password, saltHex, iterations);
  return timingSafeEqualString(computed.hashHex, expectedHashHex);
}

export async function hashRecoveryCode(
  pepper: string,
  userId: string,
  code: string,
): Promise<string> {
  return hmacSha256Hex(pepper, `${userId}:recovery:${normalizeRecoveryCode(code)}`);
}

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(value));
  return toHex(new Uint8Array(digest));
}

export async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, encoder.encode(message));
  return toHex(new Uint8Array(sig));
}

export function timingSafeEqualString(a: string, b: string): boolean {
  const bytesA = encoder.encode(a);
  const bytesB = encoder.encode(b);
  if (bytesA.length !== bytesB.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < bytesA.length; i += 1) {
    diff |= bytesA[i]! ^ bytesB[i]!;
  }
  return diff === 0;
}

export interface AccessTokenClaims {
  sub: string;
  did: string;
  sid: string;
  iat: number;
  exp: number;
  typ: "access";
}

export async function signAccessToken(
  secret: string,
  claims: Omit<AccessTokenClaims, "typ">,
): Promise<string> {
  const headerB64 = base64UrlEncode(encoder.encode(JSON.stringify({ alg: "HS256", typ: "JWT" })));
  const payloadB64 = base64UrlEncode(
    encoder.encode(JSON.stringify({ ...claims, typ: "access" })),
  );
  const signingInput = `${headerB64}.${payloadB64}`;
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, encoder.encode(signingInput)));
  return `${signingInput}.${base64UrlEncode(sig)}`;
}

export async function verifyAccessToken(
  secret: string,
  token: string,
  nowMs: number,
): Promise<AccessTokenClaims | null> {
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [headerB64, payloadB64, sigB64] = parts as [string, string, string];
  const signingInput = `${headerB64}.${payloadB64}`;
  let sigBytes: Uint8Array;
  try {
    sigBytes = base64UrlDecode(sigB64);
  } catch {
    return null;
  }
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const ok = await crypto.subtle.verify("HMAC", key, sigBytes, encoder.encode(signingInput));
  if (!ok) return null;

  try {
    const claims = JSON.parse(decoder.decode(base64UrlDecode(payloadB64))) as Partial<AccessTokenClaims>;
    if (
      claims.typ !== "access" ||
      typeof claims.sub !== "string" ||
      typeof claims.did !== "string" ||
      typeof claims.sid !== "string" ||
      typeof claims.exp !== "number" ||
      typeof claims.iat !== "number"
    ) {
      return null;
    }
    if (claims.exp * 1000 <= nowMs) return null;
    return claims as AccessTokenClaims;
  } catch {
    return null;
  }
}
