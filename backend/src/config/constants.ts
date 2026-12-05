export const ARGON2_OPTIONS = {
  // argon2id, tuned for an interactive login endpoint (not a batch job).
  memoryCost: 19456, // ~19 MB
  timeCost: 2,
  parallelism: 1,
};

export const REFRESH_TOKEN_BYTES = 48;

export const LOGIN_RATE_LIMIT = {
  windowMs: 15 * 60 * 1000,
  max: 10,
};

export const REGISTER_RATE_LIMIT = {
  windowMs: 15 * 60 * 1000,
  max: 10,
};

// Module 11: Analytics and Reporting. Ids match the game's map list (Scripts/main_menu.gd).
export const ANALYTICS = {
  destinations: ["lighthouse_point", "bistro", "babusar_top", "deosai"] as const,
  // FR6.1 business rule: shorter sessions are ignored
  minSessionSeconds: 10,
  // A day; longer values are treated as a client error
  maxSessionSeconds: 24 * 60 * 60,
  // RecommendDestinations weights (report Table 4.1)
  popularityLikesWeight: 0.6,
  popularityTimeWeight: 0.4,
  scorePopularityWeight: 0.5,
  scoreUserTimeWeight: 0.5,
  likedBonus: 0.2,
};
