import { PrismaClient } from "@prisma/client";
import argon2 from "argon2";

const prisma = new PrismaClient();

async function main() {
  const adminPasswordHash = await argon2.hash("admin-dev-password", { type: argon2.argon2id });
  const userPasswordHash = await argon2.hash("user-dev-password", { type: argon2.argon2id });

  await prisma.user.upsert({
    where: { email: "admin@example.com" },
    update: {},
    create: {
      email: "admin@example.com",
      passwordHash: adminPasswordHash,
      role: "ADMIN",
      displayName: "Dev Admin",
    },
  });

  await prisma.user.upsert({
    where: { email: "user@example.com" },
    update: {},
    create: {
      email: "user@example.com",
      passwordHash: userPasswordHash,
      role: "USER",
      displayName: "Dev User",
    },
  });

  console.log("Seeded admin@example.com / admin-dev-password and user@example.com / user-dev-password");
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
