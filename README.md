# Volunteer Signup — Phase 2

Volunteer Signup lets organizers create events with roles and time-bounded shifts, and lets volunteers claim open shifts. Phase 2 keeps the same features, API, and database schema as Phase 1 and changes only how the application is delivered on AWS.

The product specifications are maintained in the separate [Volunteer Signup specifications repository](https://github.com/ranayum/volunteer-signup-cloud-project). The Phase 1 implementation is in [volunteer-signup-monolith](https://github.com/cs390f26/volunteer-signup-monolith).

## Architecture

- **Pages:** the HTML, CSS, and JavaScript in `ui/` are served from an S3 website bucket. The bucket has its own create, upload, and delete scripts and is not part of the API deployment.
- **API:** Flask serves only the JSON API, with `flask-cors` because the pages and the API are different origins. In production it runs under gunicorn on EC2 instances in an Auto Scaling group (1 to 3 instances) behind an Application Load Balancer, which checks `GET /health`.
- **Database:** the `Events`, `Roles`, and `Shifts` tables are in Amazon DynamoDB. Instances reach them with the `LabInstanceProfile` role, so no AWS keys are stored on them.
- **Security:** the load balancer accepts HTTP on port 80 from anywhere. The instances accept HTTP only from the load balancer's security group, with no SSH.

The browser loads the pages from S3, and the JavaScript calls the load balancer directly. On a laptop the same code runs with the pages on port 8080, the API on port 5000, and DynamoDB Local on port 8000; the `.env` file selects local or production settings, so no code changes are needed between them.

See [docs/architecture.svg](docs/architecture.svg) for the diagram.

## Documentation

- [Development setup](docs/development.md): run the pages, the API, and DynamoDB Local; load or reset data; run tests
- [Deployment](docs/deploy.md): create and delete the API stack and the website bucket, upload the pages, test scaling
- [Known issues](docs/known-issues.md)
- [Team Git process](docs/process.md)

## Quick start (local)

Create and activate a virtual environment, then install the dependencies and project package:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pip install -e .
cp config/example.env .env
```

Run the unit and integration tests:

```bash
pytest
```

Start DynamoDB Local, create the tables, and run the API (requires Docker):

```bash
scripts/run_local.sh
```

In a second terminal, with the virtual environment active, serve the pages:

```bash
scripts/serve-ui.sh
```

Open [http://localhost:8080/index.html](http://localhost:8080/index.html). [http://127.0.0.1:5000/health](http://127.0.0.1:5000/health) returns `{"status": "ok"}` when the API can reach its tables.

## Deploy to AWS (one command)

With working AWS CLI credentials and the branch pushed to GitHub:

```bash
scripts/deploy-all.sh <BUCKET_NAME>   # API stack, website bucket, upload the pages
scripts/delete-all.sh <BUCKET_NAME>   # delete the API stack, then the bucket
```

The bucket is separate from the API stack. [docs/deploy.md](docs/deploy.md) explains each step and the single-step scripts.
