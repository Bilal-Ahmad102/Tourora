import { describe, expect, it } from "vitest";
import request from "supertest";
import { createApp } from "../src/app";
import { prisma } from "../src/db/prisma";

const app = createApp();

async function login(email: string, role?: "ADMIN") {
  const credentials = { email, password: "hunter2pass" };
  await request(app).post("/auth/register").send(credentials).expect(201);
  if (role) await prisma.user.update({ where: { email }, data: { role } });
  const res = await request(app).post("/auth/login").send(credentials).expect(200);
  return `Bearer ${res.body.accessToken as string}`;
}

const session = (destinationId: string, timeSpentSeconds: number) => ({
  destinationId,
  timeSpentSeconds,
  visitedPois: ["lighthouse", "lighthouse"],
  navigationMode: "third_person",
  device: "desktop",
});

describe("analytics", () => {
  it("requires a logged in user", async () => {
    await request(app).post("/analytics/sessions").send(session("bistro", 300)).expect(401);
  });

  it("stores a session with the like state and ignores sessions under 10 seconds", async () => {
    const auth = await login("traveler@example.com");
    await request(app).put("/analytics/likes/lighthouse_point").set("Authorization", auth).expect(204);
    await request(app).post("/analytics/sessions").set("Authorization", auth).send(session("lighthouse_point", 300)).expect(201);
    await request(app).post("/analytics/sessions").set("Authorization", auth).send(session("bistro", 9)).expect(204);

    const logs = await prisma.analyticsLog.findMany();
    expect(logs).toHaveLength(1);
    expect(logs[0]).toMatchObject({ destinationId: "lighthouse_point", timeSpentSeconds: 300, liked: true, visitedPois: ["lighthouse"] });
  });

  it("rejects unknown destinations and modes", async () => {
    const auth = await login("bad@example.com");
    await request(app).post("/analytics/sessions").set("Authorization", auth).send(session("atlantis", 60)).expect(400);
    await request(app)
      .post("/analytics/sessions")
      .set("Authorization", auth)
      .send({ ...session("bistro", 60), navigationMode: "flying" })
      .expect(400);
  });

  it("keeps one like per user per destination, and unliking removes it", async () => {
    const auth = await login("liker@example.com");
    await request(app).put("/analytics/likes/deosai").set("Authorization", auth).expect(204);
    await request(app).put("/analytics/likes/deosai").set("Authorization", auth).expect(204);
    expect(await prisma.destinationLike.count()).toBe(1);
    await request(app).delete("/analytics/likes/deosai").set("Authorization", auth).expect(204);
    expect(await prisma.destinationLike.count()).toBe(0);
  });

  it("recommends the destinations the user spent time in and liked first", async () => {
    const auth = await login("recs@example.com");
    await request(app).post("/analytics/sessions").set("Authorization", auth).send(session("babusar_top", 600)).expect(201);
    await request(app).put("/analytics/likes/bistro").set("Authorization", auth).expect(204);

    const res = await request(app).get("/analytics/recommendations").set("Authorization", auth).expect(200);
    const ids = res.body.recommendations.map((r: { destinationId: string }) => r.destinationId);
    expect(ids).toHaveLength(4);
    expect(ids.slice(0, 2)).toEqual(["babusar_top", "bistro"]);
    expect(res.body.recommendations[1].liked).toBe(true);
  });

  it("shows the aggregated report to administrators only", async () => {
    const user = await login("user2@example.com");
    await request(app).post("/analytics/sessions").set("Authorization", user).send(session("deosai", 120)).expect(201);
    await request(app).get("/analytics/report").set("Authorization", user).expect(403);

    const admin = await login("admin2@example.com", "ADMIN");
    const res = await request(app).get("/analytics/report").set("Authorization", admin).expect(200);
    expect(res.body.destinations[0]).toEqual({ destinationId: "deosai", likes: 0, totalTimeSeconds: 120, sessions: 1, popularity: 0.4 });
    expect(JSON.stringify(res.body)).not.toContain("user2@example.com");
  });
});
