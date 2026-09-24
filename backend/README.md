# Bistro Auth Backend

Authentication and session management API (Tourora SDS Module 6), built with
Express, Prisma, and PostgreSQL. Sessions use short-lived JWT access tokens
paired with a rotating, database-backed refresh token, so sessions can be
revoked server-side and reused/stolen refresh tokens are detected.

## Setup

```bash
cd backend
docker compose up -d          # starts Postgres only
cp .env.example .env          # then edit JWT_ACCESS_SECRET for anything beyond local dev
npm install
npx prisma migrate dev --name init
npm run seed                  # creates admin@example.com / user@example.com
npm run dev
```

Server listens on `http://localhost:4000` by default.

## Endpoints

| Method | Path | Auth | Body |
|---|---|---|---|
| POST | `/auth/register` | none | `{ email, password, displayName? }` |
| POST | `/auth/login` | none | `{ email, password }` |
| POST | `/auth/refresh` | none (refresh token is the credential) | `{ refreshToken }` |
| POST | `/auth/logout` | Bearer access token | `{ refreshToken }` |
| GET | `/auth/me` | Bearer access token | — |
| PATCH | `/auth/me/preferences` | Bearer access token | `{ preferences: {...} }` |

Access tokens expire in 15 minutes. A request with an expired token gets
`401 { "error": "TOKEN_EXPIRED" }` — call `/auth/refresh` to get a new pair.
If refresh also fails you get `401 { "error": "SESSION_INVALID" }`, meaning
the session is gone for good and the client should return to the login screen.

## Manual verification walkthrough

```bash
# 1. Register
curl -s -X POST localhost:4000/auth/register -H 'Content-Type: application/json' \
  -d '{"email":"test@example.com","password":"hunter2pass"}'

# 2. Login (capture accessToken + refreshToken from the response)
curl -s -X POST localhost:4000/auth/login -H 'Content-Type: application/json' \
  -d '{"email":"test@example.com","password":"hunter2pass"}'

# 3. Access a protected route
curl -s localhost:4000/auth/me -H "Authorization: Bearer $ACCESS"

# 4. Update preferences
curl -s -X PATCH localhost:4000/auth/me/preferences \
  -H "Authorization: Bearer $ACCESS" -H 'Content-Type: application/json' \
  -d '{"preferences":{"textSize":"large"}}'

# 5. Refresh
curl -s -X POST localhost:4000/auth/refresh -H 'Content-Type: application/json' \
  -d "{\"refreshToken\":\"$REFRESH\"}"

# 6. Logout
curl -s -X POST localhost:4000/auth/logout -H "Authorization: Bearer $ACCESS" \
  -H 'Content-Type: application/json' -d "{\"refreshToken\":\"$REFRESH\"}"

# 7. Confirm the now-revoked refresh token is rejected
curl -s -X POST localhost:4000/auth/refresh -H 'Content-Type: application/json' \
  -d "{\"refreshToken\":\"$REFRESH\"}"   # expect 401 SESSION_INVALID
```

## Tests

```bash
npm test
```

Requires the Postgres container from `docker compose up -d` to be running
(tests hit the real database, truncating `users`/`sessions` before each case).

## Explicitly out of scope (see plan doc)

Google/OAuth login, Godot client-side integration, and every other Tourora
module beyond the `Role` enum needed for RBAC plumbing.
