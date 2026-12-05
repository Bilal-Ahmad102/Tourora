import express, { Express } from "express";
import cors from "cors";
import helmet from "helmet";
import { authRouter } from "./modules/auth/auth.routes";
import { weatherRouter } from "./modules/weather/weather.routes";
import { analyticsRouter } from "./modules/analytics/analytics.routes";
import { errorHandler } from "./middleware/errorHandler";

export function createApp(): Express {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(express.json());

  app.get("/health", (_req, res) => res.status(200).json({ status: "ok" }));
  app.use("/auth", authRouter);
  app.use("/weather", weatherRouter);
  app.use("/analytics", analyticsRouter);

  app.use(errorHandler);

  return app;
}
