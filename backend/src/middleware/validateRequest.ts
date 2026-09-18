import { NextFunction, Request, Response } from "express";
import { AnyZodObject, ZodError } from "zod";
import { ApiError } from "../utils/ApiError";

// Validates req.body/params/query against a schema shaped like
// z.object({ body: ..., params: ..., query: ... }) and overwrites the
// request with the parsed (and coerced/trimmed) values.
export function validateRequest(schema: AnyZodObject) {
  return (req: Request, _res: Response, next: NextFunction): void => {
    try {
      const parsed = schema.parse({ body: req.body, params: req.params, query: req.query });
      if (parsed.body !== undefined) req.body = parsed.body;
      if (parsed.params !== undefined) req.params = parsed.params;
      if (parsed.query !== undefined) req.query = parsed.query;
      next();
    } catch (error) {
      if (error instanceof ZodError) {
        next(new ApiError(400, "VALIDATION_ERROR", "Request validation failed", error.flatten()));
        return;
      }
      next(error);
    }
  };
}
