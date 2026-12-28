# Interview Talk Track — terraform-aws-platform

Plain answers, in my own words. Short on purpose — say it like this, then let them dig.

## 60-second pitch

"This is my Terraform platform project. It builds a full AWS foundation from reusable modules — a 3-tier VPC, an EKS cluster, and a PostgreSQL RDS database. Dev and prod are separate root configs using the same modules with different settings. State is remote in S3 with DynamoDB locking. CI runs through GitHub Actions using OIDC, so there are no AWS keys stored anywhere. I built it the way I would build it at work: private subnets for the workloads and the database, least-privilege IAM, and IRSA so pods get their own scoped roles instead of using the node role."

## Architecture walk-through

1. "Start with the VPC module. Three tiers across two AZs. Public subnets for load balancers and NAT. Private subnets for the EKS nodes. Database subnets with no internet route at all."
2. "EKS sits in the private subnets. Managed node group. Control plane logs go to CloudWatch. Add-ons are managed by Terraform — VPC CNI, kube-proxy, CoreDNS, and the EBS CSI driver."
3. "The EBS CSI driver is my IRSA example. It gets its own IAM role through the cluster's OIDC provider, tied to one service account in kube-system. The nodes themselves never get volume permissions."
4. "RDS PostgreSQL goes in the database subnets. Encrypted, SSL forced, backups with point-in-time recovery. Its security group only accepts traffic from the EKS cluster security group. The master password is managed by RDS in Secrets Manager — it is not in my code."
5. "State lives in S3 with versioning and KMS encryption, locked through DynamoDB. Dev and prod share the bucket but use different state keys."
6. "CI: on a pull request we run fmt, validate, tflint, checkov, and a plan. Apply only happens on merge to main, and it applies the saved plan file."

## 10 likely questions

**1. How do you manage Terraform state?**
"Remote backend in S3, one key per environment, DynamoDB table for locking. S3 versioning is on, so if an apply goes bad I can restore the previous state version. The bucket itself is created by a small bootstrap config that runs once with local state, because the bucket cannot hold its own state before it exists."

**2. How did you design your modules?**
"Each module does one thing — VPC, EKS, RDS, IAM — takes inputs through variables, and exposes outputs. Modules never hard-code environment values. The dev and prod roots call the same modules and pass different sizes and safety settings. That is how dev gets one NAT gateway and prod gets one per AZ without duplicating code."

**3. What is IRSA and why use it?**
"IAM Roles for Service Accounts. The cluster has an OIDC provider. A Kubernetes service account can assume an IAM role through that provider, so a pod gets short-lived credentials scoped to only what it needs. Without IRSA, every pod shares the worker node's role, so one compromised pod gets every permission the node has."

**4. NAT gateways are expensive — how did you handle that trade-off?**
"One NAT gateway per AZ is the safe setup — if an AZ fails, the other AZ still has egress. But each NAT is roughly $32 a month plus data charges. So dev uses a single shared NAT and accepts that weakness, and prod pays for one per AZ. It is a variable on the VPC module, so the decision is one line per environment."

**5. How do you make plan/apply safe in CI?**
"Pull requests only plan — never apply. The checks run first: fmt, validate, tflint, checkov. On merge, the apply job applies the exact plan file that was created, not a fresh plan, so what was reviewed is what gets applied. State locking stops two runs from applying at the same time, and prod can be gated with required reviewers on the GitHub Environment."

**6. How do you detect drift?**
"Run plan on a schedule or before any apply — plan compares state against real AWS and shows anything changed by hand in the console. If somebody changed something manually, plan shows it and I decide: import it into code, or let apply put it back. The rule on my teams: console changes are for emergencies, and they get back-ported into Terraform the same day."

**7. How would you version these modules?**
"Right now they are consumed by local path inside one repo. If other teams started using them, I would move them to their own repo or registry and pin versions in the roots — `version = \"~> 1.2\"` style — so a module change never lands in prod without the root choosing to upgrade. Breaking changes get a major version bump and a changelog."

**8. How do you handle secrets?**
"No secrets in Terraform code or tfvars, ever. The RDS master password is generated and rotated by RDS in Secrets Manager. CI uses OIDC, so there are no AWS access keys in GitHub. For application secrets I would use Secrets Manager or SSM Parameter Store and let pods pull them through IRSA-scoped roles."

**9. What does Multi-AZ actually give you on RDS?**
"A synchronous standby in a second AZ. If the primary fails — hardware, AZ problem — RDS fails over automatically and the endpoint stays the same, so the app does not need a new connection string. It is not a backup and it is not read scaling; it is availability. Backups and point-in-time recovery are separate, and prod keeps 7 days."

**10. How does the EKS node group scale?**
"The managed node group has min, desired, and max set in Terraform — prod is 3 to 6. Terraform sets the boundaries; at runtime the Cluster Autoscaler or Karpenter watches pending pods and grows or shrinks the group inside those limits. Node updates are rolling with max_unavailable set to 1, so capacity never drops all at once."

## 3 trade-offs I can discuss honestly

1. **Single NAT in dev.** "I know it is a single point of failure. I chose it on purpose for cost in dev only, and I can explain exactly what breaks if that AZ goes down — private subnets in the other AZ lose internet egress until it recovers. In prod I did not make that trade."
2. **Public EKS endpoint is on by default.** "It is convenient for kubectl from a laptop, and I restricted it with public_access_cidrs. The stricter setup is private-only endpoint plus a VPN or bastion, and I would flip to that for a regulated environment. I left the variable exposed so it is a one-line change."
3. **Terraform-managed add-ons vs GitOps.** "I manage the core EKS add-ons in Terraform because they are part of the cluster build. For application-level add-ons — ingress controller, monitoring — GitOps with Argo CD is usually better, because the cluster state stays in Git and drifts get reconciled automatically. That is what my eks-gitops-platform project covers."

## If I get stuck on a question

- Go back to the flow: "The request comes into the public tier, the work happens in the private tier, the data stays in the database tier."
- State the trade-off, not just the choice: every design answer above is a cost vs safety or convenience vs security decision. Interviewers want to hear the reasoning, not a perfect answer.
