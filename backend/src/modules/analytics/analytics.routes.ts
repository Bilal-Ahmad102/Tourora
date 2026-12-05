import { Request, Response, Router } from "express";
import { z } from "zod";
import { ANALYTICS } from "../../config/constants";
import { authenticate } from "../../middleware/authenticate";
import { authorize } from "../../middleware/authorize";
import { validateRequest } from "../../middleware/validateRequest";
import { asyncHandler } from "../../utils/asyncHandler";
import { getRecommendations, getReport, recordSession, setLike } from "./analytics.service";

const destination = z.enum(ANALYTICS.destinations);

const sessionSchema = z.object({
  body: z.object({
    destinationId: destination,
    timeSpentSeconds: z.number().int().min(0).max(ANALYTICS.maxSessionSeconds),
    visitedPois: z.array(z.string().trim().min(1).max(64)).max(50).default([]),
    navigationMode: z.enum(["first_person", "third_person", "vr"]),
    device: z.enum(["desktop", "vr"]),
  }),
});

const likeSchema = z.object({ params: z.object({ destinationId: destination }) });

export const analyticsRouter = Router();

analyticsRouter.use(authenticate);

// 201 when stored, 204 when ignored for being under the minimum length
analyticsRouter.post(
  "/sessions",
  validateRequest(sessionSchema),
  asyncHandler(async (req: Request, res: Response) => {
    const stored = await recordSession(req.user!.id, req.body);
    res.status(stored ? 201 : 204).end();
  }),
);

analyticsRouter.put(
  "/likes/:destinationId",
  validateRequest(likeSchema),
  asyncHandler(async (req: Request, res: Response) => {
    await setLike(req.user!.id, req.params.destinationId, true);
    res.status(204).end();
  }),
);

analyticsRouter.delete(
  "/likes/:destinationId",
  validateRequest(likeSchema),
  asyncHandler(async (req: Request, res: Response) => {
    await setLike(req.user!.id, req.params.destinationId, false);
    res.status(204).end();
  }),
);

analyticsRouter.get(
  "/recommendations",
  asyncHandler(async (req: Request, res: Response) => {
    res.status(200).json({ recommendations: await getRecommendations(req.user!.id) });
  }),
);

analyticsRouter.get(
  "/report",
  authorize("ADMIN"),
  asyncHandler(async (_req: Request, res: Response) => {
    res.status(200).json({ destinations: await getReport() });
  }),
);
