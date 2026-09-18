import { beforeEach, afterAll } from "vitest";
import { prisma } from "../src/db/prisma";

// Keep each test isolated without needing a full test-database lifecycle —
// truncate the two tables this module owns before every test.
beforeEach(async () => {
  await prisma.session.deleteMany();
  await prisma.user.deleteMany();
});

afterAll(async () => {
  await prisma.$disconnect();
});
