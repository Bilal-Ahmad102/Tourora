import { ANALYTICS } from "../../config/constants";

export interface DestinationTotals {
  likes: number;
  timeSeconds: number;
}

export interface Recommendation {
  destinationId: string;
  score: number;
  liked: boolean;
}

/** Value divided by the largest value, so the top destination is 1 and an all-zero set stays 0. */
function normalize(value: number, max: number): number {
  return max > 0 ? value / max : 0;
}

/** Popularity[D] = 0.6 × Normalize(Likes) + 0.4 × Normalize(Time), for each destination. */
export function popularity(totals: Record<string, DestinationTotals>, destinations: readonly string[]): Record<string, number> {
  const maxLikes = Math.max(0, ...destinations.map((d) => totals[d]?.likes ?? 0));
  const maxTime = Math.max(0, ...destinations.map((d) => totals[d]?.timeSeconds ?? 0));
  const result: Record<string, number> = {};
  for (const d of destinations) {
    result[d] =
      ANALYTICS.popularityLikesWeight * normalize(totals[d]?.likes ?? 0, maxLikes) +
      ANALYTICS.popularityTimeWeight * normalize(totals[d]?.timeSeconds ?? 0, maxTime);
  }
  return result;
}

/**
 * RecommendDestinations from the report: Score[D] = 0.5 × Popularity[D] + 0.5 × Normalize(UserTime[D]),
 * plus 0.2 if the user liked D. Sorted by score, highest first; ties keep the destinations' order.
 */
export function recommend(
  totals: Record<string, DestinationTotals>,
  userTime: Record<string, number>,
  userLikes: ReadonlySet<string>,
  destinations: readonly string[],
): Recommendation[] {
  const pop = popularity(totals, destinations);
  const maxUserTime = Math.max(0, ...destinations.map((d) => userTime[d] ?? 0));
  return destinations
    .map((d) => {
      let score =
        ANALYTICS.scorePopularityWeight * pop[d] + ANALYTICS.scoreUserTimeWeight * normalize(userTime[d] ?? 0, maxUserTime);
      if (userLikes.has(d)) score += ANALYTICS.likedBonus;
      return { destinationId: d, score: Math.round(score * 1000) / 1000, liked: userLikes.has(d) };
    })
    .sort((a, b) => b.score - a.score);
}
