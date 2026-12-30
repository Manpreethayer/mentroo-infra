# mentroo-infra

Start with one production environment. The `envs/prod`, `envs/dev` and `envs/qa` roots
share code via `envs/_shared` and `modules/environment`. Each uses a distinct HCP workspace.
The app lives in `<owner>/mentroo-webapp`.

| Piece | Service | Same in every environment |
|---|---|---|
| API (`apps/api`) and board sync (`apps/collab`) | AWS ECS Fargate behind an HTTPS ALB | ✅ |
| Files: board images, recordings, books | AWS S3, three private buckets | ✅ |
| Redis | AWS ElastiCache (Valkey, TLS, auth) | ✅ |
| Postgres + Auth | Supabase project (email codes, guests) | ✅ |
| Calls | Cloudflare Realtime SFU, with Cloudflare TURN for strict networks | ✅ |
| Email | SendGrid (sign-in codes, through Supabase) | ✅ |
| Web | Vercel project with a custom domain | ✅ |
| Pipeline config | GitHub Environment (`dev`, `qa`, `prod`) | ✅ same variable names |

## Region

Everything runs in **Mumbai**: AWS `ap-south-1`, Supabase `ap-south-1`, and the web app's
server-side code on Vercel `bom1`, so the API, database and rendering sit next to each other.
`certificate_arn` must be an ACM certificate in the same region (Terraform checks this).

## What differs per environment

| Setting | dev | qa | prod |
|---|---|---|---|
| Tasks per service (api / collab) | 1–2 | **2–4** | 2–10 |
| Task size (api / collab) | 0.25 vCPU / 512 MB | 0.5 vCPU / 1 GB | 0.5 vCPU / 1 GB |
| Redis | t4g.micro, single node | t4g.small, **Multi-AZ failover** | t4g.small, Multi-AZ failover |
| NAT gateways | 1 | 1 | 1 per AZ |
| Load balancer and bucket deletion protection | off | off | on |
| Deploy | automatic | automatic | **manual run** (Release to production) |

QA deliberately mirrors production's topology: at least 2 tasks of each service and Multi-AZ
Redis. That way board sync between collab tasks (through Redis), rolling deploys, socket
draining and Redis failover are exercised before every release.

## Modules

| Module | Purpose |
|---|---|
| `modules/environment` | One full environment (everything below) |
| `modules/aws-backend` | VPC (3 AZs), ECS services, autoscaling, ALB, ElastiCache, S3 buckets, Secrets Manager, ECR, alarms, GitHub OIDC deploy role |
| `modules/supabase-project` | Postgres + Auth (email codes via SendGrid, guest sign-ins, Turnstile, the code email template) |
| `modules/vercel-web` | The Next.js app with its environment's public settings and domain |
| `modules/github-environment` | GitHub Environment with the variables and secrets the deploy job reads |
| `modules/github-identity` | The app repository's immutable GitHub identity, for the deploy role's trust policy |

### AWS backend details

- **Network:** public subnets for the load balancer, private subnets for tasks and Redis. Nothing
  else is reachable from the internet. S3 traffic from the tasks goes through a gateway
  endpoint, not the NAT.
- **Compute:** ECS Fargate services `api` (port 4100) and `collab` (port 4101), with CPU
  target-tracking autoscaling. Tasks run with a read-only root filesystem. Collab tasks share
  open boards through Redis (`COLLAB_REDIS_SYNC=true`), so any number of them can run.
- **Deploys:** rolling, zero downtime, with automatic rollback if new tasks never become healthy.
  Collab gets 60 s to store every open board before its sockets close.
- **Load balancer:** an HTTPS ALB (TLS 1.3 policy) routing `api.<domain>` and `collab.<domain>`,
  with a 1-hour idle timeout for board sockets and health checks on `/readyz`.
- **Storage:** three private S3 buckets (`board-files`, `recordings`, `documents`), encrypted,
  public access blocked, no versioning (deleting an account really erases it). Browsers read
  through signed URLs and upload books straight to `documents`, so the buckets allow the web
  origin with CORS (range requests included, for the PDF reader). The tasks' IAM role is the
  only thing that can touch them: no S3 keys are stored anywhere.
- **Secrets:** Secrets Manager, injected into containers (never in task definitions or logs).
  `INVITE_SECRET` is generated once by Terraform and kept: changing it would break every invite
  link already shared.
- **Images:** ECR with immutable tags, scanning and lifecycle cleanup. CI copies the exact image
  built once in GHCR into each environment.
- **Alarms (email):** 5xx rate > 1%, API p95 > 300 ms, unhealthy targets, Redis memory > 80%.
- **CI access:** a GitHub OIDC deploy role that only the app repo's matching GitHub environment
  can assume, with least-privilege permissions. No AWS keys are stored in GitHub.

## Deployment

See [the setup guide](docs/setup.md). For the first launch use only `mentroo-prod` in HCP,
`infra-prod` in this GitHub repository and `prod` in the app repository.

| Mode | Infra variable `TF_ENVIRONMENTS` | App variable `DEPLOY_ENVIRONMENTS` |
|---|---|---|
| Initial checks | Unset | Unset |
| Production only | `["prod"]` | `["prod"]` |
| Staged rollout later | `["dev","qa","prod"]` | `["dev","qa"]` |

Pull requests run credential-free validation and mock tests. Production-only pushes to
`main` validate infrastructure and build app images. Release operators run **Terraform**
on `main` with **plan**, review the private HCP run, then explicitly select **apply**.
The first apply creates ECS services before the images exist in ECR. The app's manual
**Release to production** workflow copies the images and deploys them.

In staged mode, pushes apply dev and then QA. A manual apply requires both to succeed before
production. The app then requires a matching live QA revision. Removing an environment from
a variable does not destroy resources.

**Before committing:** format with Terraform (CI rejects unformatted files, including
`*.auto.tfvars`).

```bash
terraform fmt -recursive
```

Validate and test locally (no accounts needed):

```bash
terraform -chdir=envs/dev init -backend=false && terraform -chdir=envs/dev validate
```

```bash
terraform -chdir=modules/environment init -backend=false && terraform -chdir=modules/environment test
```

## Cost (rough, on-demand; ap-south-1 is within about 10–15% of these)

| | dev | qa | prod (minimum) |
|---|---|---|---|
| NAT gateway(s) | ~$33 | ~$33 | ~$100 (3) |
| Load balancer | ~$18 | ~$18 | ~$20+ |
| Fargate tasks | ~$15 | ~$55 | ~$55+ (scales) |
| ElastiCache | ~$12 | ~$47 | ~$47 |
| S3, secrets, logs, ECR | ~$5 | ~$5 | ~$10+ (grows with books and recordings) |
| **Total AWS / month** | **≈ $85** | **≈ $160** | **≈ $230+** |

Plus Supabase (free for dev/qa, Pro for prod), Cloudflare Realtime (per GB of call media) and
Vercel. To cut non-prod cost later: scale dev to zero outside working hours (ECS scheduled
scaling), or share one NAT across dev and qa in a single account.
