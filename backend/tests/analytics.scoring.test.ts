import { describe, expect, it } from "vitest";
import { popularity, recommend } from "../src/modules/analytics/analytics.scoring";

const DESTINATIONS = ["a", "b", "c"] as const;

describe("popularity", () => {
  it("weights likes 0.6 and time 0.4 against the top destination", () => {
    const pop = popularity({ a: { likes: 4, timeSeconds: 100 }, b: { likes: 2, timeSeconds: 200 } }, DESTINATIONS);
    expect(pop.a).toBeCloseTo(0.6 * 1 + 0.4 * 0.5);
    expect(pop.b).toBeCloseTo(0.6 * 0.5 + 0.4 * 1);
    expect(pop.c).toBe(0);
  });

  it("is zero everywhere when nothing has been recorded", () => {
    expect(popularity({}, DESTINATIONS)).toEqual({ a: 0, b: 0, c: 0 });
  });
});

describe("recommend", () => {
  it("adds the user's own time and a 0.2 bonus for liked destinations", () => {
    const totals = { a: { likes: 1, timeSeconds: 100 }, b: { likes: 1, timeSeconds: 100 } };
    const result = recommend(totals, { b: 50 }, new Set(["c"]), DESTINATIONS);
    // a: 0.5 × 1 = 0.5; b: 0.5 × 1 + 0.5 × 1 = 1; c: 0 + 0.2
    expect(result).toEqual([
      { destinationId: "b", score: 1, liked: false },
      { destinationId: "a", score: 0.5, liked: false },
      { destinationId: "c", score: 0.2, liked: true },
    ]);
  });

  it("keeps the given order when every score ties", () => {
    expect(recommend({}, {}, new Set(), DESTINATIONS).map((r) => r.destinationId)).toEqual(["a", "b", "c"]);
  });
});
