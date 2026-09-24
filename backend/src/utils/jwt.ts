import jwt from "jsonwebtoken";
import { env } from "../config/env";
import type { Role } from "@prisma/client";

export interface AccessTokenPayload {
  sub: string;
  role: Role;
}

export function signAccessToken(payload: AccessTokenPayload): string {
  return jwt.sign(payload, env.JWT_ACCESS_SECRET, { expiresIn: env.JWT_ACCESS_TTL });
}

export function verifyAccessToken(token: string): AccessTokenPayload & jwt.JwtPayload {
  return jwt.verify(token, env.JWT_ACCESS_SECRET) as AccessTokenPayload & jwt.JwtPayload;
}

// Clients need to know how long the access token they were just handed is
// good for, so they can proactively refresh instead of waiting for a 401.
export function accessTokenExpiresInSeconds(token: string): number {
  const decoded = jwt.decode(token, { json: true });
  if (decoded?.exp && decoded.iat) {
    return decoded.exp - decoded.iat;
  }
  throw new Error("Failed to decode freshly signed access token");
}
