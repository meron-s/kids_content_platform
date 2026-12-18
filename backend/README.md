# Ethio Kids — Backend API

Production-ready backend API service for **Ethio Kids**, built with **Node.js, Express, TypeScript, Prisma ORM, and PostgreSQL**, implementing the developer technical specification from Rise Creative Technology PLC.

---

## 🏗️ Architecture & Project Structure

The project uses a clean **modular functional architecture** (`src/modules/`) with endpoints divided into **Mobile** and **Admin** namespaces:

```
ethio_kids_backend/
├── prisma/
│   ├── schema.prisma          # PostgreSQL models (Users, Profiles, RefreshTokens, VerificationCodes)
│   └── seed.ts                # Database seeder (Super Admin & demo parent with children)
├── src/
│   ├── config/
│   │   ├── env.ts             # Strongly-typed runtime environment validation (Zod)
│   │   └── database.ts        # PrismaClient singleton with graceful lifecycle management
│   ├── errors/
│   │   ├── app-error.ts       # Custom AppError subclasses (NotFound, Unauthorized, Forbidden, etc.)
│   │   └── error-codes.ts     # Standardized error code constants
│   ├── middlewares/
│   │   ├── auth.middleware.ts # JWT authentication, Role enforcement & Parent PIN verification
│   │   ├── error.middleware.ts# Centralized error handler formatting all API error envelopes
│   │   ├── not-found.middleware.ts # 404 handler
│   │   ├── request-logger.middleware.ts # Performance & request latency logging
│   │   └── validate.middleware.ts # Zod request validation (body, params, query)
│   ├── modules/
│   │   ├── admin/             # Admin back-office module (Dashboard, Users, Creators moderation)
│   │   │   ├── admin.controller.ts
│   │   │   ├── admin.routes.ts
│   │   │   ├── admin.schema.ts
│   │   │   ├── admin.service.ts
│   │   │   └── admin.types.ts
│   │   ├── auth/              # Complete Auth flow (Register, Login, Refresh, Verify, PIN)
│   │   │   ├── auth.controller.ts
│   │   │   ├── auth.routes.ts
│   │   │   ├── auth.schema.ts
│   │   │   ├── auth.service.ts
│   │   │   └── auth.types.ts
│   │   ├── health/            # System & database health probe
│   │   │   ├── health.controller.ts
│   │   │   ├── health.routes.ts
│   │   │   └── health.service.ts
│   │   └── parent/            # Parent account & Child viewing profiles (Section 4.1 & 13.2)
│   │       ├── parent.controller.ts
│   │       ├── parent.routes.ts
│   │       ├── parent.schema.ts
│   │       └── parent.service.ts
│   ├── routes/
│   │   ├── admin.routes.ts    # Admin root router (/api/v1/admin)
│   │   ├── mobile.routes.ts   # Mobile root router (/api/v1/mobile)
│   │   └── index.ts           # API v1 aggregator
│   ├── utils/
│   │   ├── logger.ts          # Structured console logger
│   │   └── response.ts        # Ethio Kids standard API response wrapper
│   ├── app.ts                 # Express application factory & middleware setup
│   └── server.ts              # HTTP listener & graceful shutdown (SIGINT / SIGTERM)
├── postman/                   # Postman collection & environment for testing
├── docker-compose.yml         # Local PostgreSQL container configuration
├── tsconfig.json              # Strict TypeScript configuration
└── package.json
```

---

## 📡 Divided API Endpoints

### 1. Mobile APIs (`/api/v1/mobile`)

#### Authentication (`/api/v1/mobile/auth`)
| Method | Endpoint | Description | Auth Required |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/mobile/auth/register` | Register new Parent (Phone or Email) | No |
| `POST` | `/api/v1/mobile/auth/register-creator` | Register Creator (starts in `PENDING_REVIEW`) | No |
| `POST` | `/api/v1/mobile/auth/login` | Login with Phone or Email + Password | No |
| `POST` | `/api/v1/mobile/auth/refresh` | Rotate and issue new Access & Refresh tokens | No |
| `POST` | `/api/v1/mobile/auth/verify-phone` | Verify phone with 6-digit OTP code | No |
| `POST` | `/api/v1/mobile/auth/verify-email` | Verify email with code | No |
| `POST` | `/api/v1/mobile/auth/forgot-password` | Request password reset code | No |
| `POST` | `/api/v1/mobile/auth/reset-password` | Reset password using verified code | No |
| `GET` | `/api/v1/mobile/auth/me` | Get current user, parent profile & child list | `Bearer Token` |
| `POST` | `/api/v1/mobile/auth/verify-pin` | Verify parent 4-digit PIN | `Bearer Token` |
| `POST` | `/api/v1/mobile/auth/logout` | Revoke active refresh token session | `Bearer Token` |

#### Parent & Children (`/api/v1/mobile/parent`)
| Method | Endpoint | Description | Auth Required |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/mobile/parent/profile` | Get parent account profile | `Bearer Token` (`PARENT`) |
| `PUT` | `/api/v1/mobile/parent/profile` | Update parent full name, language, or PIN | `Bearer Token` (`PARENT`) |
| `GET` | `/api/v1/mobile/parent/children` | List all child viewing profiles | `Bearer Token` (`PARENT`) |
| `POST` | `/api/v1/mobile/parent/children` | Add new child profile (age band, limits, bedtime) | `Bearer Token` (`PARENT`) |
| `PUT` | `/api/v1/mobile/parent/children/:id` | Update child profile restrictions | `Bearer Token` (`PARENT`) |
| `DELETE`| `/api/v1/mobile/parent/children/:id` | Delete child profile (Requires `parentPin` in body) | `Bearer Token` |

---

### 2. Admin APIs (`/api/v1/admin`)

*All admin endpoints require `Bearer Token` with role `ADMIN`, `SUPER_ADMIN`, or `MODERATOR`.*

| Method | Endpoint | Description | Query / Body Params |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/admin/dashboard` | Platform metrics (total users, parents, children, creators, pending) | None |
| `GET` | `/api/v1/admin/users` | List platform users with pagination & search | `?page=1&limit=10&role=PARENT&search=...` |
| `GET` | `/api/v1/admin/users/:id` | Get user details with all associated profiles | None |
| `PUT` | `/api/v1/admin/users/:id/status` | Update user status (suspends/revokes sessions) | `{ "status": "SUSPENDED", "reason": "..." }` |
| `GET` | `/api/v1/admin/creators` | List creators with status filter & search | `?page=1&limit=10&status=PENDING_REVIEW` |
| `POST` | `/api/v1/admin/creators/:id/approve` | Approve creator account | None |
| `POST` | `/api/v1/admin/creators/:id/reject` | Reject creator submission with reason | `{ "reason": "Missing documents" }` |

---

### 3. System Health
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/v1/health` | System uptime & PostgreSQL connection status |

---

## 🧪 Postman Collection

Import [`postman/ethio_kids_api.postman_collection.json`](postman/ethio_kids_api.postman_collection.json) and [`postman/ethio_kids_local.postman_environment.json`](postman/ethio_kids_local.postman_environment.json).
- Calling **Login** auto-saves `accessToken` for Mobile APIs.
- Calling **Admin Login** auto-saves `adminAccessToken` for Admin APIs.
