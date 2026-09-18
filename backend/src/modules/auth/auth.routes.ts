import { Router } from "express";
import { authenticate } from "../../middleware/authenticate";
import { validateRequest } from "../../middleware/validateRequest";
import { loginRateLimit, registerRateLimit } from "../../middleware/rateLimit";
import {
  loginSchema,
  logoutSchema,
  refreshSchema,
  registerSchema,
  updatePreferencesSchema,
} from "./auth.validation";
import {
  loginHandler,
  logoutHandler,
  meHandler,
  refreshHandler,
  registerHandler,
  updatePreferencesHandler,
} from "./auth.controller";

export const authRouter = Router();

authRouter.post("/register", registerRateLimit, validateRequest(registerSchema), registerHandler);
authRouter.post("/login", loginRateLimit, validateRequest(loginSchema), loginHandler);
authRouter.post("/refresh", validateRequest(refreshSchema), refreshHandler);
authRouter.post("/logout", authenticate, validateRequest(logoutSchema), logoutHandler);
authRouter.get("/me", authenticate, meHandler);
authRouter.patch("/me/preferences", authenticate, validateRequest(updatePreferencesSchema), updatePreferencesHandler);
