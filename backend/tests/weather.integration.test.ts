import { afterEach, describe, expect, it, vi } from "vitest";
import request from "supertest";

vi.mock("../src/config/env", async (importOriginal) => {
  const original = await importOriginal<typeof import("../src/config/env")>();
  return { ...original, env: { ...original.env, OPENWEATHER_API_KEY: "test-key" } };
});

const { createApp } = await import("../src/app");
const app = createApp();

const credentials = { email: "weather@example.com", password: "hunter2pass" };

async function login() {
  await request(app).post("/auth/register").send(credentials).expect(201);
  const res = await request(app).post("/auth/login").send(credentials).expect(200);
  return res.body.accessToken as string;
}

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("GET /weather", () => {
  it("requires a logged in user", async () => {
    await request(app).get("/weather?lat=36.95&lon=-122.03").expect(401);
  });

  it("rejects coordinates out of range", async () => {
    const token = await login();
    await request(app).get("/weather?lat=200&lon=0").set("Authorization", `Bearer ${token}`).expect(400);
  });

  it("returns the current weather from OpenWeatherMap", async () => {
    const token = await login();
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          weather: [{ id: 500, main: "Rain", description: "light rain" }],
          wind: { speed: 4.2 },
          main: { temp: 14.5 },
        }),
      ),
    );
    vi.stubGlobal("fetch", fetchMock);

    const res = await request(app)
      .get("/weather?lat=36.9515&lon=-122.0268")
      .set("Authorization", `Bearer ${token}`)
      .expect(200);

    expect(res.body).toEqual({
      conditionId: 500,
      main: "Rain",
      description: "light rain",
      windSpeed: 4.2,
      temperature: 14.5,
    });
    const url = fetchMock.mock.calls[0][0] as string;
    expect(url).toContain("lat=36.9515&lon=-122.0268");
    expect(url).toContain("appid=test-key");
  });
});
