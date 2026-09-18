import rateLimit from "express-rate-limit";
import { LOGIN_RATE_LIMIT, REGISTER_RATE_LIMIT } from "../config/constants";

export const loginRateLimit = rateLimit({
  windowMs: LOGIN_RATE_LIMIT.windowMs,
  max: LOGIN_RATE_LIMIT.max,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: "RATE_LIMITED", message: "Too many login attempts, try again later" },
});

export const registerRateLimit = rateLimit({
  windowMs: REGISTER_RATE_LIMIT.windowMs,
  max: REGISTER_RATE_LIMIT.max,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: "RATE_LIMITED", message: "Too many registration attempts, try again later" },
});
