# Development Setup

This guide explains how to configure the Financial Management System after cloning the repository.

## 1. Requirements

- Node.js 22 (the version used by the CI workflow in `.github/workflows/ci.yml`)
- npm
- Access to the team's Supabase project URL and publishable key

## 2. Install dependencies

The project uses npm and includes a `package-lock.json`.

Once the package manifest and lockfile are synchronized, install dependencies from the repository root:

```bash
npm ci
```

`npm ci` installs dependencies from the lockfile without rewriting it. It requires `package.json` and `package-lock.json` to be in sync.

**Known setup limitation:** The current main branch has a previously identified package-lock synchronization issue. If `npm ci` reports a lockfile mismatch, stop and report the error rather than running `npm install` or regenerating either lockfile. The lockfile repair is being handled separately.

The repository also contains `bun.lockb`. Do not regenerate or edit either lockfile as part of ordinary local setup.

## 3. Create your local `.env` file

Copy the committed template:

```bash
cp .env.example .env
```

Then open `.env` and replace each placeholder value with your Supabase project's configuration:

- Replace `https://your-project.supabase.co` with your Supabase project URL.
- Replace `your-supabase-publishable-key` with your Supabase project's publishable key. You can find it in the Supabase dashboard under the project's API settings.

Only use the **publishable** key. Never put a service-role key or any other secret key in `.env`. Variables prefixed with `VITE_` are embedded into the browser bundle and are visible to anyone who loads the app.

## 4. `.env` vs `.env.example`

| File | Purpose | Commit it? |
|---|---|---|
| `.env` | Your local configuration with real project values | **No, never** |
| `.env.example` | A safe template that contains only placeholder values | Yes |

`.gitignore` excludes `.env` and other `.env.*` files but keeps `.env.example` tracked. Before committing, run `git status` and confirm that `.env` is not listed.

If you add a new environment variable, add it to `.env.example` with a placeholder value. Never add real credentials to it.

## 5. Supported environment variables

`src/integrations/supabase/client.ts` reads the following variables:

| Variable | Used for |
|---|---|
| `VITE_SUPABASE_URL` | Supabase project URL, available in the browser through `import.meta.env` |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Supabase publishable key, available in the browser through `import.meta.env` |
| `SUPABASE_URL` | Server-side fallback URL, read from `process.env` during server-side rendering |
| `SUPABASE_PUBLISHABLE_KEY` | Server-side fallback publishable key, read from `process.env` during server-side rendering |

The client uses the `VITE_`-prefixed value when it is set and otherwise falls back to the unprefixed server-side value. If neither the URL nor the key can be resolved, the client throws a "Missing Supabase environment variables" error. In most cases, set all four variables to the same values.

## 6. Development and test commands

These commands come from the `scripts` section of `package.json`:

| Command | What it does |
|---|---|
| `npm run dev` | Starts the Vite development server |
| `npm test` | Runs the Vitest suite once (`vitest run`) |
| `npm run lint` | Runs ESLint on the whole project |
| `npm run lint:changed` | Lints only the files changed on your branch (also run in CI) |
| `npm run build` | Creates a production build |
| `npm run build:dev` | Creates a build in development mode |
| `npm run preview` | Serves the production build locally |
| `npm run format` | Formats the repository with Prettier (this rewrites files) |

To run a single test file:

```bash
npx vitest run path/to/file.test.ts
```

Before opening a pull request, run the same checks as CI:

```bash
npm test
npm run lint:changed
npm run build
```

## 7. Related documentation

- [`AUTOMATED-TESTING.md`](AUTOMATED-TESTING.md): testing and CI details
- [`F14-TEST-ENVIRONMENT.md`](F14-TEST-ENVIRONMENT.md): running against an isolated local Supabase stack
- [`ARCHITECTURE.md`](ARCHITECTURE.md): system architecture overview
