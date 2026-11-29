import { env } from "../../config/env";
import { ApiError } from "../../utils/ApiError";

const OPENWEATHER_URL = "https://api.openweathermap.org/data/2.5/weather";

export interface CurrentWeather {
  // OpenWeatherMap condition code, e.g. 800 = clear, 5xx = rain
  conditionId: number;
  main: string;
  description: string;
  windSpeed: number;
  temperature: number;
}

// The parts of OpenWeatherMap's current weather response we use
interface OpenWeatherResponse {
  weather: { id: number; main: string; description: string }[];
  wind: { speed: number };
  main: { temp: number };
}

// The API key stays here on the server; the game only ever calls /weather.
export async function getCurrentWeather(lat: number, lon: number): Promise<CurrentWeather> {
  if (!env.OPENWEATHER_API_KEY) {
    throw new ApiError(503, "WEATHER_UNAVAILABLE", "Live weather is not configured on the server");
  }

  const url = `${OPENWEATHER_URL}?lat=${lat}&lon=${lon}&units=metric&appid=${env.OPENWEATHER_API_KEY}`;
  const res = await fetch(url);
  if (!res.ok) {
    throw new ApiError(502, "WEATHER_UPSTREAM_ERROR", `OpenWeatherMap returned ${res.status}`);
  }

  const data = (await res.json()) as OpenWeatherResponse;
  return {
    conditionId: data.weather[0].id,
    main: data.weather[0].main,
    description: data.weather[0].description,
    windSpeed: data.wind.speed,
    temperature: data.main.temp,
  };
}
