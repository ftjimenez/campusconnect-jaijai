# CampusConnect Jaijai deployment

Use this setup for a separate class demo from [ftjimenez/campusconnect-jaijai](https://github.com/ftjimenez/campusconnect-jaijai) on `main`. This patch is based on commit `808e3d9`. Start with a new database, an independent Render Blueprint, and a new Vercel project. This guide describes the intended result. It does not indicate that any resources are live.

**Use fictional data only.** In the supplied application, any registered account can list, create, edit, and delete student records. The Flutter client caches student data on the device. This patch keeps those application permissions intact. Before using actual school data, enforce authorization and per-user cache isolation, test them, and upgrade Laravel 11 to a supported release. Laravel 11 security support ended March 12, 2026.

## 1. Prepare GitHub

Use this patch once, on the original repository. If you already applied an earlier version, compare the changes before proceeding. If this file is already on GitHub alongside `Dockerfile` and `render.yaml`, continue to step 2. Otherwise save the patch in Downloads. Run the following in a PowerShell window from a parent folder where the new checkout does not exist yet.

```powershell
$patch = Join-Path $HOME 'Downloads\jaijai-deploy-808e3d9.patch'
git clone --branch main https://github.com/ftjimenez/campusconnect-jaijai.git jaijai-deploy
if ($LASTEXITCODE -ne 0) { throw 'Clone failed. Check the folder and repository access.' }
Set-Location jaijai-deploy
git apply --check --index $patch
if ($LASTEXITCODE -ne 0) { throw 'Patch does not match this checkout. Inspect the changed files.' }
git apply --index $patch
if ($LASTEXITCODE -ne 0) { throw 'Patch failed.' }
git diff --cached --stat
git diff --cached --check
if ($LASTEXITCODE -ne 0) { throw 'Check the staged changes before committing.' }
git commit -m "Prepare isolated CampusConnect Jaijai deployment"
if ($LASTEXITCODE -ne 0) { throw 'Commit failed.' }
git push origin main
```

If the branch is protected, push the commit to a new branch and merge a pull request into `main`. Confirm that the repo shows `Dockerfile`, `render.yaml` and `campusconnect_mobile/vercel-build.sh`. Keep all secrets out of GitHub. The original local ZIP contains an `.env` file, logs, caches and dependencies. Do not upload that ZIP.

## 2. Create a fresh TiDB database

Open [TiDB Cloud](https://tidbcloud.com/) and create a **Starter** instance named `campusconnect-jaijai`. Choose **MySQL Compatible**, **AWS**, and **Singapore**. Confirm a **$0 spending limit** before clicking Create. No existing cluster or database needs to be reset.

Run this once in the new instance's SQL Editor.

```sql
CREATE DATABASE campusconnect_jaijai CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
SHOW TABLES FROM campusconnect_jaijai;
```

The result should have zero tables. If the database already exists, confirm the instance and use a fresh target. Do not erase an existing database. Use the Connect dialog to obtain the new TLS hostname, port and full username, including its prefix. Use a dedicated account with privileges confined to this database, including the schema permissions needed for migrations. Keep the password private.

## 3. Launch the API on Render

In [Render](https://dashboard.render.com/), choose **New → Blueprint** and select the new repository, branch `main`, file `render.yaml`. Review the preview. Expect one new Docker web service called `campusconnect-jaijai-api` on the free plan in Singapore. If the name is taken, give the new service a unique name in the Blueprint. Leave previous services alone. Free web services in the same workspace share the 750 monthly free instance hours. Check usage if more than one service runs there.

| Render prompt | Value |
|---|---|
| `DB_HOST` | New TiDB hostname alone, without a protocol or port |
| `DB_USERNAME` | Full username from the new connection |
| `DB_PASSWORD` | Password for that account, entered only in Render |

The Blueprint supplies `DB_PORT=4000`, `DB_CONNECTION=mysql` and `DB_DATABASE=campusconnect_jaijai`. Match the port to TiDB's Connect dialog. The image uses the system CA bundle for server verification. Render generates a persistent secret to derive the Laravel key. Preserve it on redeploys. The app uses `RENDER_EXTERNAL_URL` for `APP_URL`.

The Docker build lints PHP and checks migrations using in-memory SQLite. On startup, Laravel checks the TiDB target and runs pending migrations. The image excludes local environment files, demo seeders, the preview HTML file and logs. Leave the Docker Command override empty. Wait for **Live** and copy the actual Render origin. Append these paths to check it.

| Path | Expected result |
|---|---|
| `/up` | HTTP 200 for Laravel boot |
| `/api/v1/health` | HTTP 200 with `success` set to true |
| `/api/v1/ready` | HTTP 200 with `ready` set to true when the users table is readable |

The first two checks alone cannot prove database access. After migrations and before registering anyone, run the following in the new TiDB instance.

```sql
SELECT COUNT(*) AS tables_created FROM information_schema.tables
WHERE table_schema = 'campusconnect_jaijai';
SELECT COUNT(*) AS migrations_applied FROM campusconnect_jaijai.migrations;
SELECT COUNT(*) AS user_count FROM campusconnect_jaijai.users;
SELECT COUNT(*) AS student_count FROM campusconnect_jaijai.students;
```

This revision has 12 migrations. Expect 17 tables including migration history, 12 migration entries, zero user accounts and zero student records. The previous deployment's demo accounts and seed commands do not apply here.

## 4. Launch Flutter Web on Vercel

Use [New Project](https://vercel.com/new) to import the same repository. Select a new project, for example `campusconnect-jaijai`.

| Setting | Value |
|---|---|
| Production branch | `main` |
| Framework preset | Other |
| Root directory | `campusconnect_mobile` |
| Install command | Disabled by `vercel.json` |
| Build command | `bash vercel-build.sh` |
| Output directory | `build/web` |
| Production environment variable | `BASE_URL=https://YOUR-RENDER-HOST/api/v1` |

Replace `YOUR-RENDER-HOST` with the exact host Render assigned. Include `/api/v1` once. The build passes the URL to Flutter at compile time and checks the generated JavaScript. This value is public. Keep database credentials and the Laravel key out of Vercel. The build defaults to Flutter 3.47.8, matching the project revision in `.metadata`. Test login shortcuts appear in debug builds only. Set `FLUTTER_VERSION` only if you need another compatible release. The lockfile requires Flutter 3.47.0 or newer and Dart 3.13 or newer within the 3.x series.

## 5. Link the two origins and test

Copy the stable Vercel production origin. On the new Render service, open **Environment**, add `FRONTEND_URL=https://YOUR-VERCEL-HOST`, save and redeploy. Use the exact origin, with no path or trailing slash. Until then, browser requests from Vercel will fail the CORS check. Changing `BASE_URL` requires a new Vercel build.

With Node.js 18 or later, run the read-only checks from the repository root. Replace both sample hosts with the assigned values. Neither argument includes `/api/v1`.

```powershell
node deploy/verify.mjs https://YOUR-RENDER-HOST https://YOUR-VERCEL-HOST
```

Expect four PASS lines covering health, database readiness, CORS and protected access, and the compiled frontend. The script does not create accounts. A free Render service can take about a minute to wake up. The web client now allows up to 90 seconds per connection or receive timeout. If you want to keep the database empty, stop here.

When ready for a functional test, use **Register** with a fictional account. Sign out, sign back in, refresh, and verify the empty screens. New registrations start as students. No administrator or faculty account is created by this deployment. Existing demo seeders use fixed passwords. Do not run them on a public service.

## Troubleshooting

| Symptom | Next check |
|---|---|
| Build cannot find a Dockerfile | Check the pushed commit and repository root on Render. |
| API fails before listening | Check the TiDB hostname, full username, grant scope, port, trusted CA and database name. Read the first failed migration before retrying. Keep the existing data. |
| API works, browser login fails | Compare the browser origin with Render's `FRONTEND_URL` and verify that CORS preflight returns 204 with the matching allowed origin. |
| Flutter contacts localhost or the old backend | Correct Vercel's production `BASE_URL` and redeploy. |
| New account cannot sign in using old credentials | The new database has no accounts until registration. |

## Platform references

- [TiDB Cloud quick start](https://docs.pingcap.com/tidbcloud/tidb-cloud-quickstart/) and [TLS certificates](https://docs.pingcap.com/tidbcloud/secure-connections-to-serverless-clusters/)
- [Render Blueprint settings](https://render.com/docs/blueprint-spec) and [free service behavior](https://render.com/docs/free)
- [Vercel build settings](https://vercel.com/docs/builds/configure-a-build) and [Flutter Web deployment](https://docs.flutter.dev/deployment/web)
- [Laravel support policy](https://laravel.com/docs/11.x/releases) and [production migrations](https://laravel.com/docs/11.x/migrations)
