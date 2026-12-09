# Development setup

The app runs as two separate programs, the same way it does in production:

- **API** (Flask) on port 5000 serves only JSON. It serves no pages.
- **Website** (the static files in `ui/`) on port 8080 is served by a plain static server.

The pages and the API are different origins, so the browser only lets the pages call the API because Flask sends CORS headers (`flask-cors`, wildcard origin, which is safe because the app has no login or cookies). `ui/config.js` tells the pages where the API is.

## Python environment

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pip install -e .
playwright install
cp config/example.env .env
```

Run `source .venv/bin/activate` in every new terminal. `playwright install` downloads the test browsers once.

The values in `config/example.env` point at DynamoDB Local on `http://localhost:8000` with dummy credentials. In production none of these are set: the EC2 instance role supplies credentials and the real DynamoDB service is used.

## Running everything with one command

With Docker running:

```bash
scripts/run_local.sh
```

It creates `.env` if it is missing, starts DynamoDB Local in Docker (or reuses one already on port 8000), creates the tables, and runs the API on http://127.0.0.1:5000. Ctrl+C stops the API and the container it started. Then, in a second terminal (venv active):

```bash
python scripts/seed.py        # optional: load sample data
scripts/serve-ui.sh           # website on port 8080
```

Open http://localhost:8080/index.html.

The sections below do the same steps by hand.

## DynamoDB Local

Start DynamoDB Local bound to `127.0.0.1` only. Data is kept in `db/`, which is gitignored.

With Docker:

```bash
mkdir -p db
docker run --rm -p 127.0.0.1:8000:8000 -v "$PWD/db:/home/dynamodblocal/db" \
  amazon/dynamodb-local -jar DynamoDBLocal.jar -sharedDb -dbPath ./db
```

Or with the downloadable JAR (requires Java):

```bash
java -Djava.library.path=./DynamoDBLocal_lib -jar DynamoDBLocal.jar \
  -sharedDb -dbPath ./db -port 8000
```

## Tables and sample data

```bash
python scripts/create_tables.py      # create any missing tables
python scripts/seed.py               # load specs/sample-data.json
python scripts/seed.py --reset       # delete and recreate the tables, then load
python scripts/seed.py --file other.json
```

`--reset` only runs when `DYNAMODB_ENDPOINT_URL` points at `localhost`, `127.0.0.1`, or `::1`, so it can never wipe a real AWS table.

## Running the API

```bash
python -m volunteer_signup.app
```

Open http://127.0.0.1:5000/health. It returns `{"status": "ok"}` when DynamoDB is reachable and the tables exist, and `503` otherwise. The load balancer uses the same endpoint as its health check.

**macOS:** AirPlay Receiver also listens on port 5000. If you get an empty `403` with `Server: AirTunes`, or `lsof -i :5000` shows `ControlCenter`, turn off AirPlay Receiver in System Settings > General > AirDrop & Handoff.

## Running the website

```bash
scripts/serve-ui.sh
```

This runs `python3 -m http.server 8080 --directory ui`. Open http://localhost:8080/index.html. The static server does not map `/create` to `create.html`, so links and test URLs include the `.html` filename.

`ui/config.js` sets `API_BASE` to `http://localhost:5000` for development. Never commit a production address there: `scripts/upload-site.sh` writes the real address into a temporary copy at upload time (see `docs/deploy.md`).

## Tests

```bash
pytest tests
ruff check src tests scripts
```

These use moto instead of DynamoDB Local, so they need no running database. `tests/conftest.py` provides `db` (empty tables) and `seeded_db` (loaded with `specs/sample-data.json`).

The Playwright UI tests in `tests_ui/` need **DynamoDB Local, the API on port 5000, and the website on port 8080** all running:

```bash
pytest tests_ui
```

They check that the API is healthy before starting, load pages from port 8080, and empty the tables before each test.

## Code layout

```text
src/volunteer_signup/
  app/        Flask app factory (factory.py) and API route blueprints (routes/)
  service/    application rules between the routes and the database
  db/         DynamoDB access: tables.py, reads.py, writes.py, seed.py
  config/     settings loaded from .env
ui/           static website: HTML pages, styles.css, config.js
scripts/      run_local.sh, serve-ui.sh, upload-site.sh, seed.py, create_tables.py
tests/        API and database tests (moto)
tests_ui/     Playwright browser tests
```

Only `db/` imports boto3.