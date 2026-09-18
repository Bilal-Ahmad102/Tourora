import { Prisma } from "@prisma/client";
import { prisma } from "../../db/prisma";
import { ApiError } from "../../utils/ApiError";
import { hashPassword, verifyPassword } from "../../utils/password";
import { accessTokenExpiresInSeconds, signAccessToken } from "../../utils/jwt";
import { createSession, rotateSession } from "./session.service";
import type { AuthTokens, LoginResult, PublicUser } from "./auth.types";

interface RequestContext {
  userAgent?: string;
  ipAddress?: string;
}

function toPublicUser(user: {
  id: string;
  email: string;
  role: PublicUser["role"];
  displayName: string | null;
  preferences: unknown;
}): PublicUser {
  return {
    id: user.id,
    email: user.email,
    role: user.role,
    displayName: user.displayName,
    preferences: user.preferences,
  };
}

export async function register(input: {
  email: string;
  password: string;
  displayName?: string;
}): Promise<PublicUser> {
  const passwordHash = await hashPassword(input.password);

  try {
    const user = await prisma.user.create({
      data: {
        email: input.email,
        passwordHash,
        displayName: input.displayName,
      },
    });
    return toPublicUser(user);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === "P2002") {
      throw new ApiError(409, "EMAIL_TAKEN", "An account with this email already exists");
    }
    throw error;
  }
}

async function issueTokensFor(userId: string, role: PublicUser["role"], ctx: RequestContext): Promise<AuthTokens> {
  const accessToken = signAccessToken({ sub: userId, role });
  const refreshToken = await createSession(userId, ctx);
  return { accessToken, refreshToken, expiresIn: accessTokenExpiresInSeconds(accessToken) };
}

export async function login(
  input: { email: string; password: string },
  ctx: RequestContext = {}
): Promise<LoginResult> {
  const user = await prisma.user.findUnique({ where: { email: input.email } });

  // Deliberately generic error: never reveal whether the email exists.
  if (!user || !(await verifyPassword(user.passwordHash, input.password))) {
    throw new ApiError(401, "INVALID_CREDENTIALS", "Email or password is incorrect");
  }

  const tokens = await issueTokensFor(user.id, user.role, ctx);
  return { ...tokens, user: toPublicUser(user) };
}

export async function refresh(rawRefreshToken: string, ctx: RequestContext = {}): Promise<LoginResult> {
  const rotated = await rotateSession(rawRefreshToken, ctx);
  const user = await prisma.user.findUniqueOrThrow({ where: { id: rotated.userId } });
  const accessToken = signAccessToken({ sub: user.id, role: user.role });

  return {
    accessToken,
    refreshToken: rotated.refreshToken,
    expiresIn: accessTokenExpiresInSeconds(accessToken),
    user: toPublicUser(user),
  };
}

export async function getProfile(userId: string): Promise<PublicUser> {
  const user = await prisma.user.findUniqueOrThrow({ where: { id: userId } });
  return toPublicUser(user);
}

export async function updatePreferences(
  userId: string,
  preferences: Record<string, unknown>
): Promise<PublicUser> {
  const existing = await prisma.user.findUniqueOrThrow({ where: { id: userId } });
  const existingPreferences =
    typeof existing.preferences === "object" && existing.preferences !== null
      ? (existing.preferences as Record<string, unknown>)
      : {};

  const user = await prisma.user.update({
    where: { id: userId },
    data: { preferences: { ...existingPreferences, ...preferences } },
  });
  return toPublicUser(user);
}
