import { prisma } from "../../db/prisma";
import { env } from "../../config/env";
import { ApiError } from "../../utils/ApiError";
import { generateRefreshToken, hashSha256 } from "../../utils/tokens";

interface RequestContext {
  userAgent?: string;
  ipAddress?: string;
}

function refreshTokenExpiry(): Date {
  const days = env.REFRESH_TOKEN_TTL_DAYS;
  return new Date(Date.now() + days * 24 * 60 * 60 * 1000);
}

// Issues a brand new refresh token/session pair for a freshly authenticated user.
export async function createSession(userId: string, ctx: RequestContext = {}): Promise<string> {
  const rawToken = generateRefreshToken();
  await prisma.session.create({
    data: {
      userId,
      refreshTokenHash: hashSha256(rawToken),
      userAgent: ctx.userAgent,
      ipAddress: ctx.ipAddress,
      expiresAt: refreshTokenExpiry(),
    },
  });
  return rawToken;
}

// Validates a presented refresh token and rotates it: the old session row is
// marked revoked (pointing at what replaced it) and a new one is created.
// Presenting an already-revoked token again — i.e. reuse of a stolen or
// already-rotated token — revokes every session belonging to that user as a
// compromise response, satisfying SEC-3/SEC-4.
export async function rotateSession(
  rawToken: string,
  ctx: RequestContext = {}
): Promise<{ userId: string; refreshToken: string }> {
  const hash = hashSha256(rawToken);
  const session = await prisma.session.findUnique({ where: { refreshTokenHash: hash } });

  if (!session) {
    throw new ApiError(401, "SESSION_INVALID", "Refresh token is not recognized");
  }

  if (session.revoked || session.expiresAt.getTime() <= Date.now()) {
    // Either an expired session, or reuse of a token that was already
    // rotated/logged out. Either way, treat the whole session chain for
    // this user as suspect and kill it.
    await prisma.session.updateMany({
      where: { userId: session.userId, revoked: false },
      data: { revoked: true, revokedAt: new Date() },
    });
    throw new ApiError(401, "SESSION_INVALID", "Session is no longer valid");
  }

  const newRawToken = generateRefreshToken();
  const newHash = hashSha256(newRawToken);

  await prisma.$transaction([
    prisma.session.update({
      where: { id: session.id },
      data: { revoked: true, revokedAt: new Date(), replacedByHash: newHash },
    }),
    prisma.session.create({
      data: {
        userId: session.userId,
        refreshTokenHash: newHash,
        userAgent: ctx.userAgent,
        ipAddress: ctx.ipAddress,
        expiresAt: refreshTokenExpiry(),
      },
    }),
  ]);

  return { userId: session.userId, refreshToken: newRawToken };
}

// Explicit, server-side session termination (logout) — not just the client
// discarding its copy of the token.
export async function revokeSession(userId: string, rawToken: string): Promise<void> {
  const hash = hashSha256(rawToken);
  const session = await prisma.session.findUnique({ where: { refreshTokenHash: hash } });

  if (!session || session.userId !== userId) {
    throw new ApiError(401, "SESSION_INVALID", "Refresh token is not recognized");
  }

  await prisma.session.update({
    where: { id: session.id },
    data: { revoked: true, revokedAt: new Date() },
  });
}
