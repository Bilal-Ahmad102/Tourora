import { PrismaClient } from "@prisma/client";

// A single shared client for the process — avoids exhausting Postgres
// connections from ts-node-dev's hot-reload re-instantiating the client.
export const prisma = new PrismaClient();
