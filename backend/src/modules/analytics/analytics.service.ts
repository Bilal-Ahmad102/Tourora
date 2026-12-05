import { prisma } from "../../db/prisma";
import { ANALYTICS } from "../../config/constants";
import { DestinationTotals, popularity, recommend } from "./analytics.scoring";

export interface SessionInput {
  destinationId: string;
  timeSpentSeconds: number;
  visitedPois: string[];
  navigationMode: string;
  device: string;
}

/** Stores a finished tour (FR5.10, FR6.1). Returns false when it is too short to keep. */
export async function recordSession(userId: string, input: SessionInput): Promise<boolean> {
  if (input.timeSpentSeconds < ANALYTICS.minSessionSeconds) return false;
  const like = await prisma.destinationLike.findUnique({
    where: { userId_destinationId: { userId, destinationId: input.destinationId } },
  });
  await prisma.analyticsLog.create({
    data: { userId, ...input, visitedPois: [...new Set(input.visitedPois)], liked: like !== null },
  });
  return true;
}

/** FR1.7: liking twice is the same as liking once. */
export async function setLike(userId: string, destinationId: string, liked: boolean): Promise<void> {
  if (liked) {
    await prisma.destinationLike.upsert({
      where: { userId_destinationId: { userId, destinationId } },
      update: {},
      create: { userId, destinationId },
    });
  } else {
    await prisma.destinationLike.deleteMany({ where: { userId, destinationId } });
  }
}

async function totalsByDestination(): Promise<Record<string, DestinationTotals & { sessions: number }>> {
  const [likes, time] = await Promise.all([
    prisma.destinationLike.groupBy({ by: ["destinationId"], _count: { _all: true } }),
    prisma.analyticsLog.groupBy({ by: ["destinationId"], _sum: { timeSpentSeconds: true }, _count: { _all: true } }),
  ]);
  const totals: Record<string, DestinationTotals & { sessions: number }> = {};
  for (const d of ANALYTICS.destinations) totals[d] = { likes: 0, timeSeconds: 0, sessions: 0 };
  for (const row of likes) if (totals[row.destinationId]) totals[row.destinationId].likes = row._count._all;
  for (const row of time) {
    if (!totals[row.destinationId]) continue;
    totals[row.destinationId].timeSeconds = row._sum.timeSpentSeconds ?? 0;
    totals[row.destinationId].sessions = row._count._all;
  }
  return totals;
}

/** FR6.3: every destination for this user, best first, with whether they liked it. */
export async function getRecommendations(userId: string) {
  const [totals, mine, likes] = await Promise.all([
    totalsByDestination(),
    prisma.analyticsLog.groupBy({ by: ["destinationId"], where: { userId }, _sum: { timeSpentSeconds: true } }),
    prisma.destinationLike.findMany({ where: { userId }, select: { destinationId: true } }),
  ]);
  const userTime: Record<string, number> = {};
  for (const row of mine) userTime[row.destinationId] = row._sum.timeSpentSeconds ?? 0;
  return recommend(totals, userTime, new Set(likes.map((l) => l.destinationId)), ANALYTICS.destinations);
}

/** FR6.4: aggregated totals only, no per-user rows, ranked by popularity. */
export async function getReport() {
  const totals = await totalsByDestination();
  const pop = popularity(totals, ANALYTICS.destinations);
  return ANALYTICS.destinations
    .map((d) => ({
      destinationId: d,
      likes: totals[d].likes,
      totalTimeSeconds: totals[d].timeSeconds,
      sessions: totals[d].sessions,
      popularity: Math.round(pop[d] * 1000) / 1000,
    }))
    .sort((a, b) => b.popularity - a.popularity);
}
