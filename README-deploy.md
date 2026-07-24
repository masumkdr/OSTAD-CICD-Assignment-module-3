# CI/CD Pipeline for a Node.js Application

A GitHub Actions pipeline that tests a Node.js/Express app on a GitHub-hosted runner, passes
the test report between jobs as an artifact, and deploys to a **self-hosted runner on AWS EC2**
using PM2.

**Pipeline run:** https://github.com/masumkdr/OSTAD-CICD-Assignment-module-3/actions/runs/30109752794 


---

## Pipeline Overview

```
push to main
     │
     ├─► test  (ubuntu-latest, GitHub-hosted)
     │     npm ci → mocha → capture to file → upload artifact
     │
     │   ✓ only if tests pass
     ▼
   deploy  (self-hosted, linux, nodeapp — AWS EC2)
         download artifact → display it → deploy.sh → health check
```

### Test job
Runs on GitHub's hosted Ubuntu. Installs with `npm ci`, runs `npm run check` (Mocha), writes
output to `test-results/test-results.txt`, and uploads it as the `test-results` artifact.

### Deploy job
Depends on `test` via `needs:`. Downloads the artifact, prints its contents, then runs
`deploy.sh` on the EC2 runner and verifies both routes with `curl`.

---

## Self-Hosted Runner

AWS EC2 (Ubuntu 24.04) with an Elastic IP. Labels: `self-hosted`, `Linux`, `X64`, `nodeapp`.

```bash
# environment
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt-get install -y nodejs git rsync
sudo npm install -g pm2

# register + run as a service
cd ~/actions-runner
./config.sh --url https://github.com/<YOUR-USERNAME>/<YOUR-REPO> --token <TOKEN>
sudo ./svc.sh install && sudo ./svc.sh start
```

Security group: port 22 (SSH, my IP) and port 3000 (app, public). No inbound rule needed for
GitHub — the runner connects outbound.

---

## Deployment

`deploy.sh` syncs the code out of the runner workspace and restarts it under PM2:

```bash
rsync -a --delete <source> ~/apps/node-app
npm ci --omit=dev
pm2 delete masum-node-app || true
pm2 start ~/apps/masum-node-app/src/server.js --name masum-node-app
pm2 save
```

Deploying outside `_work/` matters — the runner wipes that directory on every checkout.

---

## Repository Structure

```
.
├── .github/workflows/ci-cd.yml     # Pipeline: test + deploy jobs
├── docs/
│   ├── screenshots/                # Execution evidence
│   │   ├── 01-workflow-test-to-deploy.png
│   │   ├── 02-test-jobs-log.png
│   │   ├── 03-artifacts-test-results.png
│   │   ├── 04-health-check.png
│   │   ├── 05-runner-details.png
│   │   └── 06-browser-output.png
│   └── test-results/test-results.txt
├── src/server.js                   # Express app
├── test/                           # Mocha tests
├── deploy.sh                       # Deployment script
└── package.json
```

---

## Evidence

**Workflow run — test → deploy**
![Workflow run](docs/screenshots/01-workflow-test-to-deploy.png)

**Test job results**
![Test job](docs/screenshots/02-test-jobs-log.png)

**Artifact uploaded**
![Artifact](docs/screenshots/03-artifacts-test-results.png)

**Deployment and health check**
![Health check](docs/screenshots/04-health-check.png)

**Self-hosted runner**
![Runner](docs/screenshots/05-runner-details.png)

**Application running**
![Browser](docs/screenshots/06-browser-output.png)

Full test report: [`docs/test-results/test-results.txt`](docs/test-results/test-results.txt)

---

## Challenges and Solutions

| Challenge | Solution |
|---|---|
| `npm run check \| tee` returned tee's exit code, so failing tests passed the job | Used `${PIPESTATUS[0]}` to get Mocha's real exit code |
| Artifact was skipped on failed runs (steps after a failure are skipped by default) | Added `if: always()` to the summary and upload steps |
| `npm ci` hung 25+ min; default job timeout is 360 min | Added `timeout-minutes` at job and step level |
| Runner died when the SSH session closed (`./run.sh` is foreground) | Installed as a systemd service via `svc.sh` |
| nvm-installed Node invisible to the runner service | Installed Node 22 system-wide via NodeSource |
| PM2 pointed into `_work/`, which the runner wipes each run | `deploy.sh` rsyncs to `~/apps/node-app` |
| Self-hosted runner exposed to fork PRs on a public repo | Gated deploy with `if: github.event_name != 'pull_request'` |
| `deploy.sh` committed as `100644`, not executable | `git update-index --chmod=+x deploy.sh` |
| Used `actions/upload-artifacts@v4` (plural) — action not found | Corrected to `actions/upload-artifact@v4` |

---

## Running Locally

```bash
npm install
npm run check     # tests
npm start         # http://localhost:3000
```
