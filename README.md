# ClearStream

ClearStream is a demo trade-event processing pipeline with a React operations dashboard, a Spring Boot API, and a single-host AWS deployment. The pipeline guarantees **idempotent outcomes** for accepted trades across at-least-once Kafka delivery by combining Redis fingerprints, a PostgreSQL unique event key, and transactional position updates. It is an interview/demo system, not a production brokerage execution system.

## Assumptions and service availability

- The AWS region defaults to `ap-south-1` (Mumbai). CodeCommit lists Mumbai as a supported region, as do the pipeline services used here. CodeCommit returned to general availability for new customers in November 2025; account policies can still restrict service creation. [AWS region list](https://docs.aws.amazon.com/codecommit/latest/userguide/regions.html) · [AWS CodeCommit announcement](https://aws.amazon.com/blogs/devops/aws-codecommit-returns-to-general-availability/)
- The design uses one public EC2 host because there is no load balancer, NAT Gateway, managed database, or managed Kafka. Only port 8080 is admitted, and only from the IPv4 `/32` in `my_ip`. SSH is off; use Session Manager.
- The app is built for `linux/amd64`, matching the default x86_64 `t3.small` host. The EC2 console is the final authority for which instance families are Free Tier eligible in your account and region.
- No Terraform state backend is created. The local Terraform state contains the SecureString input value; protect `infra/terraform.tfstate` and never commit it. `infra/terraform.tfvars` is ignored by Git.
- A Terraform destroy removes the app, ECR images, versioned S3 objects, and checkpoint history. Export anything you need first.
- The project’s “Free Tier Guard” is usage guidance, not a guarantee of a zero bill. Free plan eligibility, credits, region, account age, and current AWS offers matter. AWS Budgets sends alerts; it does not stop services or cap charges.

## Prerequisites and account checks

Install Git, Docker Desktop with Docker Compose v2, Terraform `1.6+`, and AWS CLI v2. Configure AWS credentials (for example, `aws configure sso`) with permissions to create the resources in `infra/`.

1. In **Billing and Cost Management → Free Tier / Cost and Usage**, confirm your account plan, credit balance, and expiry date. AWS’s current Free plan lasts up to six months or until eligible credits run out, whichever comes first. Accounts created before a Free Tier plan change can have different offers. See [AWS Free Tier plans](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier-plans.html).
2. In the EC2 launch wizard, filter for **Free tier eligible** and verify `t3.small` is allowed in `ap-south-1` for your account. AWS’s current EC2 page lists `t3.small` as eligible, but account/region/offer conditions apply. The instance has 2 GiB RAM; `t3.micro` is too small for this four-container Kafka/Postgres/Redis/app demo.
3. Find your current public IPv4 address and set it as `my_ip = "x.x.x.x/32"`. The app is unreachable from other addresses. If your ISP changes your IP, update the variable and apply again.
4. Confirm Docker Desktop can run Linux/amd64 containers and that `aws sts get-caller-identity --region ap-south-1` returns the intended account.

To see instance types the account marks as eligible (then still confirm in the console):

```bash
aws ec2 describe-instance-types \
  --region ap-south-1 \
  --filters Name=free-tier-eligible,Values=true \
  --query 'InstanceTypes[].InstanceType' \
  --output table
```

## Local run (no AWS required)

From the repository root:

```bash
cp .env.example .env
docker compose --env-file .env -f deploy/docker-compose.yml up --build
```

On PowerShell, replace the copy command with `Copy-Item .env.example .env`. The first run downloads the pinned service images and builds the React dashboard into the Spring Boot image. The frontend has a `VITE_USE_MOCK=true` development mode; normal local Compose uses the API at the same origin.

- Dashboard: <http://localhost:8080>
- Health: <http://localhost:8080/actuator/health>
- Prometheus metrics: <http://localhost:8080/actuator/prometheus>
- API stats: <http://localhost:8080/api/v1/stats>

The optional local Prometheus/Grafana profile is off by default. Enable it with:

```bash
docker compose --env-file .env -f deploy/docker-compose.yml --profile monitoring up --build
```

Prometheus is at <http://localhost:9090>; Grafana is at <http://localhost:3000> (`admin` and `GRAFANA_ADMIN_PASSWORD` from `.env`). The monitoring profile consumes about 384 MiB extra and is best left off on the 2 GiB EC2 host. Stop local services with `docker compose --env-file .env -f deploy/docker-compose.yml down`; named volumes remain unless you add `--volumes`.

## Deploy with Terraform

Make your settings file and edit the example values. Use a unique database password of at least 16 allowed characters, your email, and your current public IPv4 `/32`:

```bash
cp infra/terraform.tfvars.example infra/terraform.tfvars
```

PowerShell equivalent: `Copy-Item infra/terraform.tfvars.example infra/terraform.tfvars`. Edit the copied file; do not commit it. Then:

```bash
terraform -chdir=infra init
terraform -chdir=infra plan -out clearstream.tfplan
terraform -chdir=infra apply clearstream.tfplan
```

The apply creates one VPC, public subnet, internet gateway, security group, one EC2 instance, a private CodeCommit repository, one CodePipeline, CodeBuild, CodeDeploy, ECR, two private versioned S3 buckets, Standard Parameter Store values, CloudWatch logs/alarms, EventBridge/SNS email notifications, and one monthly budget. It does not create a NAT gateway or any of the excluded managed services.

The EC2 user data installs Docker/Compose, starts the existing SSM Agent, installs the CodeDeploy agent, and configures 2 GiB swap. IMDSv2 is required. The 30 GiB gp3 root disk is encrypted. The one host has a public IP but port 8080 is limited to `my_ip`; no public SSH rule exists by default.

After apply, confirm the SNS subscription email and save the outputs:

```bash
terraform -chdir=infra output
```

Open `dashboard_url` from the configured `my_ip`. Update the app path if your public IP changes.

## Add the CodeCommit remote and push

The initial CodeCommit repository is empty. Configure the AWS credential helper once, then push your current branch as `main`:

```bash
git config --global credential.helper '!aws codecommit credential-helper $@'
git config --global credential.UseHttpPath true
git branch -M main
git remote add codecommit "$(terraform -chdir=infra output -raw codecommit_clone_url)"
git push -u codecommit main
```

If you already have a `codecommit` remote, use `git remote set-url codecommit "$(terraform -chdir=infra output -raw codecommit_clone_url)"`. A push that creates or updates `main` triggers the single pipeline through EventBridge. CodePipeline has exactly three stages: **Source → Build → Deploy**, with no approval stage.

Watch the pipeline and build logs in the AWS console under **CodePipeline → clearstream** and **CodeBuild → clearstream → Build history**. CLI checks:

```bash
aws codepipeline get-pipeline-state --name clearstream --region ap-south-1
aws codebuild list-builds-for-project --project-name clearstream --region ap-south-1
```

Confirm ECR has a short commit-SHA tag and `latest`:

```bash
aws ecr describe-images \
  --repository-name clearstream \
  --region ap-south-1 \
  --query 'imageDetails[].{tags:imageTags,pushed:imagePushedAt,size:imageSizeInBytes}' \
  --output table
```

The build runs Maven unit tests and the web build, then creates and pushes an AMD64 image. The `it` Maven profile is not run in the pipeline. CodeDeploy pulls the versioned image tag, reads the database password/config from SSM, starts Compose, and fails the deployment if `/actuator/health` does not become healthy. On a failed deployment, CodeDeploy rolls back to the previous successful revision. The deploy script keeps the previous image tag locally and removes older local tags after a successful health check; ECR retains the three newest images.

For EC2 access, use **Systems Manager → Session Manager** or:

```bash
aws ssm start-session --target "$(terraform -chdir=infra output -raw ec2_instance_id)" --region ap-south-1
```

On the instance, check `docker compose -f /opt/clearstream/deploy/docker-compose.yml ps`, `docker image ls`, and `sudo cat /opt/clearstream/previous-image-uri` (if present). Container output is shipped to `/clearstream/containers` in CloudWatch Logs with seven-day retention.

## Smoke test

From the computer whose IP is set in `my_ip`:

```bash
curl -fsS "$(terraform -chdir=infra output -raw dashboard_url)/actuator/health"
curl -fsS "$(terraform -chdir=infra output -raw dashboard_url)/api/v1/stats"
curl -fsS "$(terraform -chdir=infra output -raw dashboard_url)/api/v1/positions"
```

Open the dashboard, start the simulator from **Lab**, and confirm the live status dot/feed updates. The frontend calls only the same-origin API; its mock mode can also run without AWS or the backend.

## Chaos and recovery check

The AWS profile enables crash injection for the demo. First start the simulator with a controlled load and let at least one checkpoint interval pass (30 seconds by default):

```bash
curl -fsS -X POST "$(terraform -chdir=infra output -raw dashboard_url)/api/v1/sim/config" \
  -H 'Content-Type: application/json' \
  -d '{"duplicatePct":5,"jitterMs":800,"burstSize":40,"eventsPerSec":50,"capacity":500,"refillPerSec":100}'
curl -fsS -X POST "$(terraform -chdir=infra output -raw dashboard_url)/api/v1/sim/start"
```

Click **Inject crash** in the Lab page. The process exits, Docker restarts it under `restart: unless-stopped`, the app restores the versioned S3 `checkpoints/latest.json` snapshot, and the Kafka consumer replays from the stored offset. The Lab report shows the expected clean digest and the recovered database digest. It should report `outputMatches: true`; investigate any `false` report before continuing. The crash endpoint is intentionally enabled only in the AWS profile (or after explicitly setting `CLEARSTREAM_ALLOW_PROCESS_EXIT=true` for an isolated local demo).

To simulate an external kill instead, use Session Manager:

```bash
cd /opt/clearstream
APP_ID=$(docker compose --env-file .env -f deploy/docker-compose.yml -f deploy/docker-compose.aws.yml ps -q app)
docker kill "$APP_ID"
```

Watch recovery with `docker compose --env-file .env -f deploy/docker-compose.yml -f deploy/docker-compose.aws.yml logs -f app` and check `/api/v1/recovery/report`. To compare behavior after a kill, keep the same database, Kafka data, simulator load, and checkpoint. A kill before the first 30-second checkpoint still replays from Kafka and relies on database idempotency.

## Rollback check

Use a disposable test branch or maintenance window. Make a deliberately broken runtime commit that still builds (for example, temporarily change the Dockerfile entrypoint to a missing JAR path), commit and push to `main`, then watch Build succeed and CodeDeploy fail its health check. CodeDeploy should redeploy the previous successful bundle/image. Revert the bad commit immediately and push the revert. Do not leave the broken revision on `main`.

## Runtime memory budget

The Compose memory caps below total 1,344 MiB on the 2 GiB `t3.small`, leaving roughly 704 MiB for Amazon Linux, Docker, the CodeDeploy/SSM agents, and filesystem cache. A 2 GiB swap file is an emergency buffer, not extra RAM.

| Container | `mem_limit` | Main cap |
| --- | ---: | --- |
| Spring Boot app | 512 MiB | `-Xms128m -Xmx384m -XX:+UseSerialGC` |
| Kafka KRaft | 448 MiB | `-Xms256m -Xmx256m -XX:+UseSerialGC` |
| Redis | 128 MiB | `maxmemory 96mb`, `noeviction` |
| PostgreSQL | 256 MiB | `shared_buffers=64MB`, `max_connections=30` |
| **Total** | **1,344 MiB** | Optional monitoring excluded |

Prometheus and Grafana each use a 192 MiB cap (384 MiB combined). Do not enable them on the small EC2 host unless you have checked current memory use; they are intended mainly for local inspection.

## Free Tier Guard

Limits vary by account age, account plan, region, and current offers. The Free plan’s included credits are not a standing free service entitlement. Check the Billing console before apply and after changes. Prices/limits below are usage ceilings, not forecasts.

| Resource | Free usage / included allowance to check | What can start costing money |
| --- | --- | --- |
| EC2 `t3.small` | Current EC2 offer marks `t3.small` Free Tier eligible; verify the type/AMI in the launch console. New-account Free plan/credits are limited by time and credit balance. | Running hours after eligible free usage/credits, CPU surplus, snapshots, or a non-eligible AMI. `t3.small` is 2 GiB; `t3.micro` is too small for this Compose stack. [EC2 Free Tier](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-free-tier-usage.html) |
| 30 GiB gp3 EBS | gp3 is an eligible EBS volume type under the current EC2 offer. | Storage/IOPS beyond the account’s included usage; the disk remains billable while the instance is stopped. |
| Public IPv4 | Free Tier currently includes up to 750 EC2 public IPv4 hours per month for eligible accounts. | Public IPv4 is otherwise billed hourly (currently $0.005/hour); a stopped instance releases its dynamic public IP. [VPC pricing](https://aws.amazon.com/vpc/pricing/) |
| CodePipeline V1 | One active V1 pipeline per month is free. | More active V1 pipelines; pipeline S3 artifacts. This project deliberately creates one V1 pipeline. [CodePipeline pricing](https://aws.amazon.com/codepipeline/pricing/) |
| CodeBuild `BUILD_GENERAL1_SMALL` | 100 build minutes/month with on-demand `general1.small`, for new and existing customers. | Minutes over 100, artifact/log storage, and associated service usage. Avoid frequent pushes. [CodeBuild pricing](https://aws.amazon.com/codebuild/pricing/) |
| CodeCommit | AWS lists an indefinite Free Tier offer; the first five active users are covered. | More active identities, repository storage and Git request overages. CodeBuild/CodePipeline identities count as active users. [CodeCommit pricing](https://aws.amazon.com/codecommit/pricing/) |
| Private ECR | 500 MB/month private storage for one year for new ECR customers. | Stored image bytes over the limit and transfers. Lifecycle policy keeps the newest three tags; check actual image size in the console. [ECR pricing](https://aws.amazon.com/ecr/pricing/) |
| S3 artifacts + checkpoints | New-account credits may cover usage; older offers have included a small Standard storage/request allowance (check current Billing offers). | Artifact/cache/checkpoint bytes, requests, version history, and transfer. Both buckets expire current and old versions after seven days; destroy permanently removes their contents. [S3 pricing](https://aws.amazon.com/s3/pricing/) |
| CloudWatch Logs + alarms | 5 GB/month log data and 10 standard alarm metrics are currently listed in CloudWatch’s Free Tier. This stack creates two basic EC2 alarms. | Log ingestion beyond 5 GB, queries/storage, and alarm metrics over the included allowance. Seven-day retention limits storage duration, not ingestion. [CloudWatch pricing](https://aws.amazon.com/cloudwatch/pricing/) |
| Standard Parameter Store | Standard parameters and standard-throughput requests have no additional charge. | Advanced tier, high-throughput requests, or other paid Systems Manager features. The SecureString uses the AWS-managed KMS key. [Parameter Store](https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html) |
| SNS email | First 1,000 email deliveries/month are free. | Email deliveries over the allowance. Confirm the subscription email to receive pipeline alerts. [SNS pricing](https://aws.amazon.com/sns/pricing/) |
| VPC, IGW, EventBridge, CodeDeploy, IAM, Budgets | No NAT Gateway, load balancer, or Elastic IP is created. | Data transfer, non-covered usage, and tax can still apply. Budgets are alerts, not a hard spending stop; AWS warns notifications can arrive after costs accrue. [Budget alerts](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html) |

The Terraform budget defaults to **USD 5/month** and emails at 50% and 80% actual spend. Set your own threshold in `infra/terraform.tfvars`; do not treat it as a spend cap. Stop the instance when idle and destroy the stack when finished.

## Architecture

```text
git push (main)
     |
 CodeCommit --EventBridge--> CodePipeline: Source -> Build -> Deploy
                                  |             |            |
                                  |          CodeBuild        CodeDeploy
                                  |      Maven + Vite + Docker    |
                                  |       push SHA + latest to ECR |
                                  +---- S3 artifacts/cache          v
                                                        EC2 (one t3.small)
                                                         | 8080 from my_ip only
                                                         +-- Spring Boot + React
                                                         +-- Kafka KRaft
                                                         +-- Redis
                                                         +-- PostgreSQL
                                                         +-- S3 checkpoint snapshots
                                                         +-- SSM Parameter Store config
                                                         +-- CloudWatch logs/alarms
```

## Failure matrix

| Failure | Expected behavior | Operator check |
| --- | --- | --- |
| Redis unavailable | Consumer processing fails closed; the Kafka offset is not acknowledged, so the event is retried after recovery. This trades availability for avoiding a second booking. | `docker compose logs redis app`; check Redis health and `/actuator/health`. |
| Kafka rebalance | Spring Kafka reassigns the partition; single-threaded consumer processing and PostgreSQL idempotency protect repeated delivery. | Check app logs for partition assignment and Kafka health. |
| Crash after DB commit, before Kafka offset commit | Kafka can redeliver. The processed-event unique key/fingerprint makes the outcome idempotent; recovery seeks/replays from the checkpoint and reconciliation compares positions. | Check `processed_events`, `audit_log`, `/api/v1/recovery/report`, and `/api/v1/recon`. |
| Disk full | PostgreSQL/Kafka writes or Docker pulls can fail; health check or CodeDeploy validation fails. | `df -h`, `docker system df`, `docker compose logs`; preserve the previous image and free only safe old artifacts. |
| Duplicate after Redis retention expires | PostgreSQL `processed_events` remains the second durable guard and prevents duplicate booking while its row is retained. | Search `/api/v1/audit/{eventId}` and `processed_events`; inspect Redis TTL. |

## Troubleshooting (10 common failures)

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `AccessDenied` from Terraform | AWS identity lacks create/pass-role/budget permissions or an organization SCP blocks a service. | Confirm `aws sts get-caller-identity`; request the exact missing permission from the account admin. |
| `InvalidParameterValue` for `my_ip` | Not an IPv4 `/32`, or a placeholder address was left in the tfvars. | Find your current public IPv4 and update `infra/terraform.tfvars`. |
| EC2 instance type not offered | `t3.small` capacity/Free Tier eligibility differs by account or AZ. | Confirm allowed type in EC2 console; if changing type, keep x86_64 and enough memory for the four services. |
| No CodeCommit branch / pipeline source fails | First push did not create `main`, credentials are wrong, or source event rule is not active. | `git branch -M main`, verify credential helper, push `main`, then inspect CodePipeline Source. |
| Pipeline cannot fetch source | CodePipeline service role/repository policy or branch name is wrong. | Check the Source action error and confirm repository `clearstream`, branch `main`, and role policy. |
| CodeBuild reports Docker daemon unavailable | Build project is not privileged or a wrong CodeBuild image was selected. | Keep `privileged_mode = true`, `BUILD_GENERAL1_SMALL`, and `aws/codebuild/standard:7.0`. |
| ECR push denied | CodeBuild role lacks image layer permissions or repo name/region differs. | Verify `ECR_REPOSITORY=clearstream`, same `ap-south-1` region, and CodeBuild ECR policy. |
| CodeDeploy finds no instance | Instance is still booting, agent failed, or `Project=clearstream` tag is missing. | Wait for user data; check `systemctl status codedeploy-agent` and EC2 tags in the console. |
| `Unable to locate credentials`/SSM parameter read fails | Instance profile is missing, parameter path mismatch, or first boot is incomplete. | Check the EC2 profile, `/clearstream/config/*`, `/clearstream/db/password`, and the SSM managed-instance status. |
| App health never becomes healthy | DB password mismatch, Flyway/schema error, Kafka/Redis not healthy, memory pressure, or bad image. | Review CloudWatch `/clearstream/containers` logs, `docker compose ps`, and the failed CodeDeploy lifecycle hook; CodeDeploy should roll back. |

## Shutdown

To stop the EC2 host when idle (the instance's EBS disk and other provisioned services remain):

```bash
aws ec2 stop-instances \
  --instance-ids "$(terraform -chdir=infra output -raw ec2_instance_id)" \
  --region ap-south-1
```

Starting it again assigns a new dynamic public IP. Refresh the `ec2_public_ip`/`dashboard_url` outputs and update `my_ip` if needed. To remove the whole stack and its retained data:

```bash
terraform -chdir=infra destroy
```

Terraform marks the artifact and checkpoint buckets/ECR repository for force deletion so the destroy is one command. Export important checkpoints, logs, source, or database data first. A new AWS Free plan ends after six months or when credits are depleted; after upgrading to a paid plan or losing eligibility, EC2, public IPv4, disk, logs, images, and other usage can be billed. Check the account Billing console and pricing pages before leaving the stack running.

## Interview talking points

- **Exactly-once outcomes = at-least-once delivery + idempotency.** Kafka can redeliver; a stable event ID/fingerprint, database unique constraint, and transactional position/audit writes prevent repeated booking.
- **Bloom filter trade-off.** It uses bounded memory to cheaply screen likely repeats, has false positives, and cannot prove a duplicate. Redis/PostgreSQL hold the durable verdict.
- **Event time vs wall clock.** Window assignment and late-event handling use `eventTimeMs` and a bounded watermark; processing time is still used for operational timestamps and checkpoint creation.
- **Snapshot state and offset together.** The checkpoint stores operator state and per-partition offsets in one JSON object, uploaded atomically to the stable S3 key; versioning retains prior snapshots for seven days. Replaying after that offset rebuilds changes committed since the snapshot.
