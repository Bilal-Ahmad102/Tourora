import type { Role } from "@prisma/client";

export interface PublicUser {
  id: string;
  email: string;
  role: Role;
  displayName: string | null;
  preferences: unknown;
}

export interface AuthTokens {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export interface LoginResult extends AuthTokens {
  user: PublicUser;
}
