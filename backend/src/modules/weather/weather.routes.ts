import { Request, Response, Router } from "express";
import { z } from "zod";
import { authenticate } from "../../middleware/authenticate";
import { validateRequest } from "../../middleware/validateRequest";
import { asyncHandler } from "../../utils/asyncHandler";
import { getCurrentWeather } from "./weather.service";

const weatherSchema = z.object({
  query: z.object({
    lat: z.coerce.number().min(-90).max(90),
    lon: z.coerce.number().min(-180).max(180),
  }),
});

export const weatherRouter = Router();

weatherRouter.get(
  "/",
  authenticate,
  validateRequest(weatherSchema),
  asyncHandler(async (req: Request, res: Response) => {
    const weather = await getCurrentWeather(Number(req.query.lat), Number(req.query.lon));
    res.status(200).json(weather);
  }),
);
