# Deployment

The system has three parts:

- **Website:** static files in an S3 bucket (`volunteer-signup-cs390`). The bucket is created and deleted by its own scripts and is **not part of the stack**.
- **API:** Flask under gunicorn on EC2 instances in an Auto Scaling group (1 to 3 instances), behind an Application Load Balancer.
- **Database:** three managed DynamoDB tables (Events, Roles, Shifts), created by the stack. Instances reach them through the `LabInstanceProfile` role, so no AWS keys are stored anywhere.

![Architecture: the browser loads pages from S3 and calls the API through the load balancer](architecture.svg)

The browser makes two kinds of requests. It loads the pages from the S3 bucket, and then the JavaScript in those pages calls the API on the load balancer directly. S3 never talks to the load balancer. The load balancer forwards each API call to a healthy instance, and the instance reads or writes DynamoDB.

The pages and the API are different origins, so Flask sends CORS headers (`flask-cors`, wildcard origin; the app has no login or cookies). The pages learn the API address from `config.js`, which the upload script writes at upload time.

For laptop setup, see [development.md](development.md).

## What you need

- The AWS CLI with working credentials. Check with `aws sts get-caller-identity`. Learner Lab credentials expire every few hours; copy a fresh block from the lab page when they do.
- Turn off the AWS CLI pager in each new terminal with `export AWS_PAGER=""`. Otherwise some commands stop at an `(END)` screen and the scripts look stuck.
- The branch you deploy pushed to GitHub. Instances clone it at boot. The default is `main`, so merge first.

## Quick version: one command each way

```bash
scripts/deploy-all.sh volunteer-signup-cs390   # steps 1 to 4: stack, bucket, upload
scripts/delete-all.sh volunteer-signup-cs390   # step 7: stack, then bucket
```

`deploy-all.sh` runs `deploy-api.sh`, creates the bucket with `create-site.sh` only if it does not exist yet, and uploads the pages with `upload-site.sh` using the stack's load balancer address. It takes an optional branch as a second argument. The bucket is still not part of the stack; these scripts only run both parts in order. The sections below explain each step.

## 1. Create the stack

```bash
scripts/deploy-api.sh            # deploys main
scripts/deploy-api.sh my-branch  # or another pushed branch
```

The script finds the default VPC and its subnets in `us-east-1a` and `us-east-1b`, then creates the stack `volunteer-signup-api` from `deploy/cloudformation.yaml`, waits for it to finish, and prints the API address. The stack contains:

- **DynamoDB:** the Events, Roles, and Shifts tables, with on-demand billing. The same keys that `scripts/create_tables.py` creates locally.
- **Security groups:** the load balancer accepts HTTP (port 80) from anywhere. The instances accept HTTP only from the load balancer's security group. There is no SSH rule and no key pair.
- **Load balancer:** an internet-facing Application Load Balancer with one HTTP listener on port 80, forwarding to a target group whose health check is `GET /health`.
- **Auto Scaling:** a launch template (Amazon Linux 2023, `t3.micro`, `LabInstanceProfile`) and a group of 1 to 3 instances across two Availability Zones. A target-tracking policy keeps average CPU near 50 percent. An instance that fails the load balancer's health check is replaced, and new instances get 300 seconds to start.

Each instance runs `deploy/userdata.sh` at first boot. It installs Python and git, clones the repo at the chosen branch, installs `requirements.txt`, copies `config/prod.env` to `.env` (region and table names only), and starts `deploy/volunteer-signup.service`, which runs gunicorn with 8 workers on port 80. The instances never create tables; the stack owns them.

The first instance needs a few minutes after the stack reports complete.

### Security notes and known limits

- **Role:** instances use `LabInstanceProfile` (the Learner Lab `LabRole`). Learner Lab does not let us create IAM roles, so we cannot give the instances a smaller role that allows only the three tables. In a normal account we would.
- **Network:** the stack uses the default VPC, so the instances are in public subnets and get public IP addresses. Their security group still accepts HTTP only from the load balancer's security group. A production setup would put them in private subnets.
- **HTTP only:** the load balancer has no HTTPS listener, because that needs a domain and a certificate. The app has no login or cookies, which is also why CORS allows any origin.
- **No secrets:** DynamoDB has no password, and the instance role supplies AWS credentials, so nothing is stored in Secrets Manager and no keys are in the repo or on the instances.

## 2. Find the load balancer address

`deploy-api.sh` prints it as `API: http://...`. To read it again later:

```bash
aws cloudformation describe-stacks --region us-east-1 --stack-name volunteer-signup-api \
  --query "Stacks[0].Outputs[?OutputKey=='LoadBalancerDNSName'].OutputValue" --output text
```

Or open the stack's **Outputs** tab in the CloudFormation console. Check the API:

```bash
curl http://<ALB-DNS-NAME>/health      # {"status": "ok"}
```

Use `http://`, not `https://`: the load balancer has only an HTTP listener.

## 3. Create the website bucket (once)

Bucket names are shared by every AWS account, and `volunteer-signup-cs390` may already be taken. Pick your own name, for example `volunteer-signup-cs390-<yourname>`, and use it in place of `volunteer-signup-cs390` in steps 3, 4, and 7.

The bucket is not part of the stack, so deleting or recreating the API deployment never deletes the site.

```bash
scripts/create-site.sh volunteer-signup-cs390
```

The script takes the bucket name as its argument. Bucket names are shared by every AWS account, so it fails if another account already owns the name. It does four things in `us-east-1`:

1. Creates the bucket.
2. Turns off **Block public access**, which new buckets have on by default.
3. Enables static website hosting with `index.html` as the index document.
4. Attaches this bucket policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "PublicReadForWebsite",
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::volunteer-signup-cs390/*"
  }]
}
```

This lets anyone read files. It allows no upload, delete, or listing. The bucket starts empty; the next step uploads the pages.

## 4. Upload the pages

```bash
scripts/upload-site.sh http://<ALB-DNS-NAME> volunteer-signup-cs390
```

The script copies `ui/` to a temporary folder, writes `config.js` there with the load balancer address (the committed `ui/config.js` keeps `localhost` and is never changed), and runs `aws s3 sync --delete`. The site is then at:

```
http://volunteer-signup-cs390.s3-website-us-east-1.amazonaws.com
```

Run the script again whenever the pages change or the load balancer address changes, for example after recreating the stack.

Check the result:

```bash
curl http://volunteer-signup-cs390.s3-website-us-east-1.amazonaws.com/config.js
```

It should show the load balancer address.

## 5. Test scaling

The scaling policy is target tracking on the group's average CPU, with a target of 50 percent. Auto Scaling creates two CloudWatch alarms from it, named `TargetTracking-volunteer-signup-auto-scaling-AlarmHigh-...` and `...-AlarmLow-...`:

- **Scale out:** average CPU above 50 percent for 3 minutes in a row.
- **Scale in:** average CPU below 35 percent for 15 minutes in a row.

The load therefore has to last several minutes. A 60 second burst never adds an instance.

```bash
hey -z 6m -c 50 http://<ALB-DNS-NAME>/events
```

In the console, watch the Auto Scaling group's **Activity** and **Monitoring** tabs, and the two alarms under CloudWatch, **Alarms**. The history on those pages is what to screenshot. It is deleted with the stack, so take the screenshots before running `scripts/delete-api.sh`.

A run on December 9, 2026 went roughly like this (about 310 requests per second, every response a 200):

| Minutes after the load started | What happened |
|---|---|
| 3.5 | The scale-out alarm fired and the group launched a second instance. |
| 6 | The load stopped. |
| 6.5 | The second instance passed its health checks and joined the load balancer. |
| 9.5 | The alarm was still in the alarm state, so the group launched a third instance. CPU is reported every 5 minutes, so the alarm lags the real load by a few minutes. |
| 10 | The scale-out alarm cleared. |
| 25.5 | The scale-in alarm fired after 15 quiet minutes and the group began removing two instances. |
| 32.5 | The group was back to one instance. Each removed instance first spends 5 minutes draining connections. |

## 6. Troubleshooting

- **No healthy targets:** EC2, Target Groups, then the **Targets** tab. A new instance needs a few minutes to boot.
- **Instance boot log:** in the EC2 console, select the instance, then **Actions**, **Monitor and troubleshoot**, **Get system log**. It includes the user data output.
- **Instance not healthy:** the target group's **Targets** tab shows why the health check fails.
- **Empty event list on the website:** open the browser console. A CORS error means the deployed branch lacks `flask-cors`. A request to `localhost` means `config.js` was not overwritten, so rerun the upload script. Confirm the address with the `curl` above.

## 7. Delete everything

```bash
scripts/delete-api.sh
```

This deletes the stack and waits until it is gone (about two minutes): the instances, Auto Scaling group, load balancer, security groups, and the DynamoDB tables **including all their data**. It does not touch the bucket. Delete the bucket separately:

```bash
scripts/delete-site.sh volunteer-signup-cs390
```

This empties the bucket and then deletes it.
