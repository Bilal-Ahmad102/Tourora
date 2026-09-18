import { NextFunction, Request, Response } from "express";
import { Prisma } from "@prisma/client";
import { ApiError } from "../utils/ApiError";
import { isProduction } from "../config/env";

// Must be registered last, after all routes.
export function errorHandler(err: unknown, _req: Request, res: Response, _next: NextFunction): void {
  if (err instanceof ApiError) {
    res.status(err.statusCode).json({ error: err.code, message: err.message, details: err.details });
    return;
  }

  if (err instanceof Prisma.PrismaClientKnownRequestError && err.code === "P2002") {
    res.status(409).json({ error: "CONFLICT", message: "Resource already exists" });
    return;
  }

  console.error(err);
  res.status(500).json({
    error: "INTERNAL_ERROR",
    message: "Something went wrong",
    ...(isProduction ? {} : { stack: err instanceof Error ? err.stack : undefined }),
  });
}
