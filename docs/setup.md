# Setup runbook: from two local repos to running environments

Follow this top to bottom. Bring environments up **one at a time**: do every step for **dev**,
check it works, then repeat Part 3 for **qa**, then **prod**. You can stop after dev for as
long as you like (≈ $85/month of AWS).

Never paste a token, key or secret into chat, code or a commit. They only go into the places
named below (HCP Terraform, GitHub settings).

**Placeholders used below**

| Placeholder | Meaning | Example |
|---|---|---|
| `<owner>` | Your GitHub user (or org) name | `mentroo` |
| `<org>` | Your HCP Terraform organization name | `mentroo` |
| `<root>` | Your domain | `mentroo.com` |
| `<env>` | `dev`, `qa` or `prod` | `dev` |
| `<host>` | The environment's web host: `dev.<root>`, `qa.<root>`, or `<root>` for prod | `dev.mentroo.com` |
| `<account-id>` | 12-digit AWS account id (top-right menu in the AWS console) | `123456789012` |

---

## Part 1: GitHub (once, ~15 min)

1. **Upgrade your GitHub account to Pro** (github.com → Settings → Billing and plans, $4/month).
   The pipelines use GitHub *Environments* with secrets; on private repos GitHub Free doesn't
   have them. (If the repos will belong to a GitHub organization, the org needs the Team plan
   instead.)
2. **Create two empty private repositories** at github.com/new: `mentroo` and
   `mentroo-infra`. Don't add a README, .gitignore or license.
3. **Push the app repo.** Its first run only verifies the code and builds images, because no
   environment is enabled yet.

   ```bash
   cd ~/Desktop/Mentroo && git remote add origin https://github.com/<owner>/mentroo.git && git push -u origin main
   ```

4. **Push the infra repo.** Its first run only validates and tests.

   ```bash
   cd ~/Desktop/mentroo-infra && git remote add origin https://github.com/<owner>/mentroo-infra.git && git push -u origin main
   ```

5. Check both repos' **Actions** tabs: the runs should be green.

---

## Part 2: Accounts and keys shared by all environments (once, ~1 hour)

Keep a private note (password manager) of each value as you collect it.

### 2.1 Domain and DNS

1. Move the domain's DNS to **Cloudflare** (free): dash.cloudflare.com → Add a site → Free plan
   → change the nameservers at your registrar to the two Cloudflare shows.
2. Wait until Cloudflare says the site is **Active** (minutes to a few hours).

### 2.2 SendGrid (sign-in codes are emailed from here)

1. app.sendgrid.com → Settings → **Sender Authentication** → **Authenticate Your Domain** →
   DNS host: Cloudflare → domain `<root>` → add the 3 CNAME records it shows in Cloudflare with
   the proxy **off** (grey cloud) → **Verify**.
2. Settings → **API Keys** → Create API Key → **Restricted Access** → enable only **Mail Send**
   (Full Access) → name `mentroo-terraform`. Copy it (shown once). → **`sendgrid_api_key`**
3. Since `<root>` is authenticated, use `no-reply@<root>` as `email_from` in every environment.

### 2.3 Supabase (Postgres + Auth)

1. supabase.com/dashboard → create an organization `mentroo` (Free plan for now).
2. Organization → **Settings** → copy the **Organization slug**. → **`supabase_organization_id`**
3. Avatar → **Account preferences → Access Tokens** → Generate new token `hcp-terraform`.
   → **`SUPABASE_ACCESS_TOKEN`**

The Free plan allows 2 active projects (dev + qa). Free projects pause after a week without
traffic; restore them from the dashboard. Upgrade the organization to Pro before prod.

### 2.4 Vercel (web app)

1. vercel.com → Account → **Settings → Tokens** → Create, scope: your team, name
   `hcp-terraform`. → **`VERCEL_API_TOKEN`** and also **`vercel_api_token`** (same value)
2. Team → **Settings → General** → copy **Team ID** (`team_…`). → **`vercel_team_id`**

### 2.5 GitHub token for Terraform (writes the app repo's Environments)

github.com → Settings → Developer settings → **Fine-grained tokens** → Generate new token:

- Name `hcp-terraform`, expiration 1 year (set a reminder to rotate it).
- Resource owner: `<owner>`. Repository access: **Only select repositories → `mentroo`**.
- Repository permissions, **Read and write**: Administration, Environments, Secrets, Variables.

→ **`GITHUB_TOKEN`**. Also note **`GITHUB_OWNER`** = `<owner>`.

### 2.6 Cloudflare Turnstile (bot check on sign-in and guest joins; recommended)

dash.cloudflare.com → **Turnstile** → Add widget → name `mentroo` → hostnames `dev.<root>`,
`qa.<root>`, `<root>` → mode Managed → Create.
→ **`turnstile_site_key`** (not secret) and **`turnstile_secret`**. Set both or neither:
Terraform refuses one without the other, because nobody could sign in.

### 2.7 HCP Terraform (state, secrets, runs)

1. app.terraform.io → sign up → create organization `<org>`.
2. Organization **Settings → Variable sets** → Create variable set `mentroo-shared`, scope
   **Apply to specific projects and workspaces** (you'll attach workspaces in Part 3). Add:

   | Category | Key | Sensitive |
   |---|---|---|
   | Environment variable | `SUPABASE_ACCESS_TOKEN` | ✅ |
   | Environment variable | `VERCEL_API_TOKEN` | ✅ |
   | Environment variable | `GITHUB_TOKEN` | ✅ |
   | Environment variable | `GITHUB_OWNER` | ❌ |
   | Terraform variable | `vercel_api_token` | ✅ |
   | Terraform variable | `sendgrid_api_key` | ✅ |
   | Terraform variable | `turnstile_secret` (if 2.6) | ✅ |

3. Organization **Settings → API tokens → Team Tokens** → create a token for team `owners`.
   → **`TF_API_TOKEN`**

### 2.8 Infra repo settings (GitHub → `mentroo-infra` → Settings → Secrets and variables → Actions)

- **Secrets** tab → New repository secret `TF_API_TOKEN` = the token from 2.7.3.
- **Variables** tab → New repository variable `TF_CLOUD_ORGANIZATION` = `<org>`.
- (`TF_ENVIRONMENTS` comes in Part 3, when the first environment is ready.)

---

## Part 3: One environment (do it for dev; repeat for qa, then prod; ~1 hour each)

### 3.1 AWS account

- **dev:** your AWS account. Sign in as an IAM user or Identity Center user with admin rights
  (not the root user). Pick region **Asia Pacific (Mumbai) ap-south-1** top-right.
- **qa:** the same account is fine. Keep `create_github_oidc_provider = false` in
  `qa.auto.tfvars` (dev already creates it) and skip step 3.2.1.
- **prod (recommended: its own account):** AWS console → **AWS Organizations** → Add an AWS
  account → Create, name `mentroo-prod`. Open it via the account menu → **Switch role** →
  account id of the new account, role `OrganizationAccountAccessRole`.

### 3.2 Let HCP Terraform into this AWS account (no stored AWS keys)

1. **Once per AWS account:** IAM → **Identity providers** → Add provider → OpenID Connect →
   Provider URL `https://app.terraform.io`, Audience `aws.workload.identity` → Add provider.
2. IAM → **Roles** → Create role → **Web identity** → Identity provider `app.terraform.io`,
   audience `aws.workload.identity` → Next → attach **AdministratorAccess** (Terraform creates
   networks, IAM roles, etc.) → name `mentroo-terraform-<env>` → Create.
3. Open the role → **Trust relationships → Edit trust policy** and replace it with (fill in
   `<account-id>`, `<org>`, `<env>`):

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Effect": "Allow",
         "Principal": { "Federated": "arn:aws:iam::<account-id>:oidc-provider/app.terraform.io" },
         "Action": "sts:AssumeRoleWithWebIdentity",
         "Condition": {
           "StringEquals": { "app.terraform.io:aud": "aws.workload.identity" },
           "StringLike": {
             "app.terraform.io:sub": "organization:<org>:project:*:workspace:mentroo-<env>:run_phase:*"
           }
         }
       }
     ]
   }
   ```

   Only the `mentroo-<env>` workspace can use this role. Copy the role **ARN**.

### 3.3 TLS certificate for the API and board-sync hosts

1. AWS **Certificate Manager** (region **ap-south-1**: a load balancer can only use a
   certificate from its own region) → Request → public certificate → names `api.<host>` and
   `collab.<host>` (for dev: `api.dev.<root>`, `collab.dev.<root>`) → DNS validation → Request.
2. Open it → for each name copy the CNAME name/value into Cloudflare (proxy **off**).
3. Wait for status **Issued** (usually under 10 minutes). Copy the ARN. → **`certificate_arn`**

### 3.4 Cloudflare Realtime (calls)

One of each per environment, so a leaked or rotated key never touches another environment:

1. dash.cloudflare.com → **Realtime → Serverless SFU** → Create application `mentroo-<env>`.
   → **`cloudflare_sfu_app_id`** and **`cloudflare_sfu_app_secret`** (shown once)
2. **Realtime → TURN Server** → Create, name `mentroo-<env>`. → the **Turn Token ID** is
   **`cloudflare_turn_key_id`**, the **API Token** (shown once) is **`cloudflare_turn_api_token`**.

The API refuses to start without all four, so Terraform refuses to plan without them too.
Browsers only ever get short-lived credentials from the API.

### 3.5 HCP Terraform workspace

1. app.terraform.io → `<org>` → **New → Workspace** → **CLI-Driven Workflow** → name
   `mentroo-<env>` → Create.
2. Workspace **Settings → General**: **Terraform Working Directory** = `envs/<env>`
   (needed because the environment uses modules from `modules/`), Execution Mode **Remote** →
   Save.
3. Workspace **Variables**:

   | Category | Key | Value | Sensitive |
   |---|---|---|---|
   | Environment variable | `TFC_AWS_PROVIDER_AUTH` | `true` | ❌ |
   | Environment variable | `TFC_AWS_RUN_ROLE_ARN` | role ARN from 3.2 | ❌ |
   | Terraform variable | `cloudflare_sfu_app_id` | from 3.4 | ✅ |
   | Terraform variable | `cloudflare_sfu_app_secret` | from 3.4 | ✅ |
   | Terraform variable | `cloudflare_turn_key_id` | from 3.4 | ✅ |
   | Terraform variable | `cloudflare_turn_api_token` | from 3.4 | ✅ |

4. Organization **Settings → Variable sets → `mentroo-shared`** → add workspace
   `mentroo-<env>` → Save.

### 3.6 Environment config (committed; contains no secrets)

```bash
cd ~/Desktop/mentroo-infra && cp envs/<env>/<env>.auto.tfvars.example envs/<env>/<env>.auto.tfvars
```

Edit `envs/<env>/<env>.auto.tfvars`: `domain` = `<host>`, `certificate_arn`, `github_owner`,
`supabase_organization_id`, `vercel_team_id`, `email_from`, `alarm_email` (a real inbox), plus
`turnstile_site_key` if you did 2.6.

Terraform discovers the numeric owner and repository IDs from `github_owner` and
`github_repository` with the existing `GITHUB_TOKEN`; there are no IDs to copy. The deploy role
trusts `repo:<owner>@<owner_id>/<repo>@<repository_id>:environment:<env>`. For an older
repository still using legacy name-only OIDC subjects, set
`github_oidc_use_immutable_subject = false`.

### 3.7 Apply

1. GitHub → `mentroo-infra` → Settings → Secrets and variables → Actions → **Variables** →
   set `TF_ENVIRONMENTS` to the environments that exist now: `["dev"]`, later
   `["dev","qa"]`, then `["dev","qa","prod"]`.
2. Open a pull request with the tfvars file:

   ```bash
   git switch -c env/<env> && git add envs/<env>/<env>.auto.tfvars && git commit -m "feat: configure <env>" && git push -u origin env/<env>
   ```

   Open the PR on GitHub. The **plan** job shows what will be created in the run summary.
3. Merge the PR. **dev/qa** apply automatically. **prod** only applies when you run it by
   hand: Actions → **Terraform** → Run workflow (branch `main`). That manual run is the
   approval.
4. Watch it in HCP Terraform (workspace → Runs). The first apply takes ~15–20 minutes (Redis
   and NAT are slow). ECS services can't start yet because no image is deployed: that's
   expected until 3.9.

### 3.8 Wire up the outputs

HCP Terraform → workspace `mentroo-<env>` → **Overview → Outputs** shows `dns`, `urls` and
`buckets`.

1. **Cloudflare DNS**, proxy **off** (grey cloud) so TLS and WebSockets end at AWS:
   - CNAME `api.<host>` → the load balancer name from `dns`
   - CNAME `collab.<host>` → the same load balancer name
2. **Web domain:** Vercel → project `mentroo-<env>-web` → **Settings → Domains** shows the exact
   record for `<host>` (normally a CNAME to Vercel for `dev`/`qa`, an A record for the root
   domain). Add it in Cloudflare, proxy off.
3. **Alarm email:** open the "AWS Notification – Subscription Confirmation" mail sent to
   `alarm_email` → Confirm subscription.

### 3.9 First app deploy

1. GitHub → `mentroo` → Settings → Secrets and variables → Actions → **Variables** → set
   `DEPLOY_ENVIRONMENTS` to the deployable environments: `["dev"]`, later `["dev","qa"]`.
   (prod is never in this list; it's released by hand, see below.)
2. Actions → **Deploy** → Run workflow (branch `main`). It builds images, copies them to this
   environment's ECR, migrates the database, rolls out ECS, deploys the web app and checks the
   running version. From now on, every merge to `main` does this automatically.
3. **prod:** Actions → **Release to production** → paste the full commit SHA that's running in
   QA → Run.

### 3.10 Check it

1. Open `https://<host>` and sign in with an email code (the email arrives from SendGrid).
2. Start a board, add an image, record a short session and play it back.
3. Add a PDF to your library and open it (the upload goes straight to S3).
4. Open the board's invite link in a second browser (or a private window) as a guest, on a
   different network if you can (a phone on mobile data), join the call from both and draw
   from both.

---

## Before prod specifically

- Supabase organization on **Pro** (prod uses `supabase_instance_size = "small"`).
- Vercel **Pro** (Hobby is for non-commercial use).
- Everything in 3.10 checked in QA, including Safari/iOS, a tablet with a stylus, a call over
  mobile data and a long recorded session.
- Legal pages reviewed and their draft notice turned off (`apps/web/src/lib/legal.ts` in the
  app repo), and the contact address there confirmed.

## Error reports (Sentry)

The web app, the API and collab report errors to Sentry when a DSN is set; without one they send
nothing. Reports carry the service, environment and commit, and a person's id at most: never
cookies, headers, request bodies, invite tokens or signed links (`packages/shared/src/scrub.ts`
in the app repo; a test checks it). Browser reports go through the web app's own origin, so the
security policy stays strict and ad blockers don't drop them.

1. sentry.io → create an organization → two projects: **`mentroo-web`** (platform Next.js) and
   **`mentroo-server`** (Node.js). One pair serves every environment: reports are tagged `dev`,
   `qa` or `prod`.
2. Each project → **Settings → Client Keys (DSN)** → copy the DSN.
   - `mentroo-web`'s DSN → **`sentry_dsn_web`** in each `<env>.auto.tfvars` (it's public anyway).
   - `mentroo-server`'s DSN → **`sentry_dsn_server`**, a sensitive Terraform variable in the
     `mentroo-shared` variable set.
3. Readable stack traces (optional, recommended): **Settings → Auth Tokens** → create a token with
   scope `project:releases` → **`sentry_auth_token`** (sensitive, in `mentroo-shared`), and set
   `sentry_org` (organization slug) and `sentry_project_web = "mentroo-web"` in the tfvars. The
   deploy then uploads the web app's source maps and deletes them from the build.
4. Apply, then deploy (the web app reads its DSN at build time).
5. **Alerts** (Sentry → Alerts → Create alert), for both projects:
   - **A new issue** in `prod` → email (and Slack, if you use it).
   - **More than 50 events in 5 minutes** in `prod` → email: something broke for many people.
   - **A resolved issue comes back** (regression) → email.
6. **Check it, in QA:** open `https://qa.<root>/` and run
   `setTimeout(() => { throw new Error('sentry check') })` in the browser console. Within a minute
   the error shows in `mentroo-web` with `environment: qa` and the deployed commit as its release.
   For the servers, a 500 from the API or a failed board save appears in `mentroo-server`.

## Rotating keys

- **Cloudflare SFU or TURN:** create a new SFU app or TURN key, set the workspace variables,
  apply, deploy the app, then delete the old one in Cloudflare.
- **SendGrid:** create a new key, update `sendgrid_api_key` in `mentroo-shared`, apply every
  environment, then delete the old key.
- **`INVITE_SECRET`:** generated by Terraform and never rotated on purpose: replacing it breaks
  every invite link already shared. To shut out an old link, reset that board's link in the app.

## Notes

- **Signed file links** are signed with the tasks' temporary AWS credentials, which AWS rotates
  every few hours, so a link can stop working before its own expiry. The PDF reader asks for a
  fresh link when a book returns 403; other files get fresh links each time a board or
  recording opens.
- **Free Supabase projects pause** after a week without traffic. Restore them from the
  dashboard; nothing in AWS needs to change.
- If an apply fails with `Project Services Unhealthy`, see
  [supabase-deployment-recovery.md](supabase-deployment-recovery.md).
