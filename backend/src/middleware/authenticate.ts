import { NextFunction, Request, Response } from "express";
import jwt from "jsonwebtoken";
import { verifyAccessToken } from "../utils/jwt";
import { ApiError } from "../utils/ApiError";

export function authenticate(req: Request, _res: Response, next: NextFunction): void {
  const header = req.get("authorization");
  const token = header?.startsWith("Bearer ") ? header.slice("Bearer ".length) : undefined;

  if (!token) {
    next(new ApiError(401, "UNAUTHENTICATED", "Missing or malformed Authorization header"));
    return;
  }

  try {
    const payload = verifyAccessToken(token);
    req.user = { id: payload.sub, role: payload.role };
    next();
  } catch (error) {
    if (error instanceof jwt.TokenExpiredError) {
      // Distinct code so the client knows to call /auth/refresh rather than
      // just re-showing a generic "not logged in" error.
      next(new ApiError(401, "TOKEN_EXPIRED", "Access token has expired"));
      return;
    }
    next(new ApiError(401, "TOKEN_INVALID", "Access token is invalid"));
  }
}
