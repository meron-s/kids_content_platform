# Kids Content Platform

A polyglot monorepo for the Kids Content Platform, encompassing the backend API, admin dashboard, and mobile application.

---

## Repository Structure

```text
kids_content_platform/
├── backend/            # Node.js / Express / TypeScript / Prisma API
├── admin/              # Next.js Admin Dashboard
├── mobile/             # Flutter Mobile Application
├── package.json        # Root workspace orchestration for Node.js services
└── .gitignore          # Unified ignores for Node, Next.js, and Flutter
```

---

## Applications & Tech Stack

| Service | Technology | Description |
| :--- | :--- | :--- |
| **Backend** | Node.js, Express, TypeScript, Prisma, PostgreSQL | Core REST API serving mobile and admin clients |
| **Admin** | Next.js, React, TypeScript | Management dashboard for content, users, and moderation |
| **Mobile** | Flutter, Dart | Cross-platform mobile app for children and parents |

---

## Getting Started

### Prerequisites
- **Node.js**: v18.0.0 or higher
- **npm**: v9.0.0 or higher
- **Flutter SDK**: v3.0.0 or higher (for mobile development)
- **PostgreSQL / Docker**: For running the database

### Backend Setup
From the repository root:
```bash
# Install backend dependencies
cd backend && npm install && cd ..

# Generate Prisma client & apply migrations
npm run prisma:generate
npm run prisma:migrate

# Start development server
npm run dev:backend
```

### Admin Setup
```bash
# Navigate to admin and run dev server
npm run dev:admin
```

### Mobile Setup
```bash
# Navigate to mobile directory
cd mobile

# Get Flutter dependencies
flutter pub get

# Run on an emulator or connected device
flutter run
```

---

## Available Root Scripts

From the repository root:

- `npm run dev:backend`: Starts the backend in development mode (with watch reload)
- `npm run build:backend`: Compiles backend TypeScript
- `npm run start:backend`: Runs compiled backend production build
- `npm run prisma:studio`: Opens Prisma Studio database GUI
- `npm run prisma:migrate`: Runs pending Prisma database migrations
- `npm run prisma:generate`: Re-generates Prisma client types
- `npm run prisma:seed`: Seeds database with initial data
- `npm run dev:admin`: Starts Next.js development server
- `npm run build:admin`: Builds Next.js production bundle
