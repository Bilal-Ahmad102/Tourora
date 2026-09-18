import { describe, expect, it } from "vitest";
import request from "supertest";
import { createApp } from "../src/app";

const app = createApp();

const credentials = { email: "test@example.com", password: "hunter2pass" };

async function registerAndLogin() {
  await request(app).post("/auth/register").send(credentials).expect(201);
  const res = await request(app).post("/auth/login").send(credentials).expect(200);
  return res.body as { accessToken: string; refreshToken: string };
}

describe("auth flow", () => {
  it("registers, logs in, and reads the profile", async () => {
    const { accessToken } = await registerAndLogin();

    const me = await request(app)
      .get("/auth/me")
      .set("Authorization", `Bearer ${accessToken}`)
      .expect(200);

    expect(me.body.email).toBe(credentials.email);
    expect(me.body.passwordHash).toBeUndefined();
  });

  it("rejects login with the wrong password", async () => {
    await request(app).post("/auth/register").send(credentials).expect(201);

    await request(app)
      .post("/auth/login")
      .send({ email: credentials.email, password: "wrong-password" })
      .expect(401);
  });

  it("rejects a refresh token that has already been rotated", async () => {
    const { refreshToken } = await registerAndLogin();

    await request(app).post("/auth/refresh").send({ refreshToken }).expect(200);
    // Reusing the same (now-rotated) refresh token must fail.
    await request(app).post("/auth/refresh").send({ refreshToken }).expect(401);
  });

  it("rejects an expired access token with TOKEN_EXPIRED", async () => {
    // An access token signed with an already-past expiry, using the same
    // secret the app validates against by default in .env.example.
    const jwt = await import("jsonwebtoken");
    const expiredToken = jwt.sign(
      { sub: "00000000-0000-0000-0000-000000000000", role: "USER" },
      process.env.JWT_ACCESS_SECRET ?? "change-me-dev-only",
      { expiresIn: -10 }
    );

    const res = await request(app)
      .get("/auth/me")
      .set("Authorization", `Bearer ${expiredToken}`)
      .expect(401);

    expect(res.body.error).toBe("TOKEN_EXPIRED");
  });
});
