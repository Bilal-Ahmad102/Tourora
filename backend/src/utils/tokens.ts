import crypto from "node:crypto";
import { REFRESH_TOKEN_BYTES } from "../config/constants";

// The raw refresh token is only ever sent to the client. The database only
// ever sees hashSha256(token) — a leaked database dump doesn't yield usable
// sessions on its own.
export function generateRefreshToken(): string {
  return crypto.randomBytes(REFRESH_TOKEN_BYTES).toString("base64url");
}

export function hashSha256(value: string): string {
  return crypto.createHash("sha256").update(value).digest("hex");
}
