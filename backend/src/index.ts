import { createApp } from "./app";
import { env } from "./config/env";

const app = createApp();

app.listen(env.PORT, () => {
  console.log(`Auth backend listening on port ${env.PORT} (${env.NODE_ENV})`);
});
