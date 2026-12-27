# blood-todo-pipeline

A tiny todo web app written in Blood 0.0.23. The Blood server serves a self-contained
HTML/JavaScript page and JSON API. The Docker image runs the compiled native
binary as a non-root user. Jenkins builds and tests it, then pushes it to GHCR.

Without DATABASE_URL, the local demo uses an in-memory store. With a PostgreSQL
connection URL, the database owns IDs and todos survive container restarts.
Render deployments require DATABASE_URL to prevent accidental loss of data.

## Local development

    docker build -t blood-todo-pipeline:local .
    docker run --rm -p 18080:8080 blood-todo-pipeline:local

With Blood 0.0.23 and Clang 16 or newer installed:

    blood pkg fetch
    blood check && blood lint && blood test
    blood build -o ./todo && ./todo

The server binds to 0.0.0.0:8080 by default, or the PORT environment variable.
To test persistence, pass the connection string of a PostgreSQL database in the
DATABASE_URL runtime environment variable. The app creates the todos table on
startup if it does not exist. Never add database secrets to Git or the Dockerfile.

    curl http://127.0.0.1:18080/
    curl -X POST -H 'content-type: application/json' -d '{"title":"milk"}' http://127.0.0.1:18080/todos
    curl http://127.0.0.1:18080/todos

## API

| Request | Response |
|---|---|
| GET / | HTML page with add form and list |
| GET /todos | 200, JSON array of {id, title, done} |
| POST /todos with a nonempty title | 201, created todo |
| Invalid POST body | 400, no changes |
| Database unavailable | 503, no silent fallback |

The shared demo list has no user accounts or authentication. Do not enter
sensitive information. Update and delete endpoints are not implemented.

## Jenkins

Docker Compose runs the app on host port 18080 and Jenkins on port 8080.
Copy .env.example to .env and fill in the local Jenkins and GHCR credentials.
Run docker compose up -d jenkins and jenkins/setup.sh to create the
ghcr-token credential and Pipeline job. Jenkins mounts the host Docker socket
for local development. Do not expose the Jenkins controller publicly.

The pipeline checks out the repo, runs the Dockerfile's Blood check, lint, test,
and build, publishes latest and the short Git SHA to GHCR, and optionally
requests a Render deploy.

## Free Render deployment

The render.yaml Blueprint specifies a free Docker web service and a free
PostgreSQL 17 database in the same region. The database accepts only private
network traffic. Render injects DATABASE_URL without committing credentials.
Create the Blueprint from this repository in the Render dashboard. The first
deployment builds the Dockerfile from the selected Git commit.

Render Free sleeps after 15 minutes of inactivity. The database preserves
todos across app restarts and redeployments. The included free Render Postgres
database expires after 30 days. For longer-lived storage use a separate
persistent PostgreSQL provider and set DATABASE_URL to its connection string.
For external databases use a verified TLS connection. Blood's native TLS and
cryptography are unaudited/pre-alpha; this is a classroom demo, not a production
service.

### Deploy through Jenkins

In Render, copy the web service's secret Deploy Hook into Jenkins as a
Secret text credential named render-deploy-hook. Never commit its value.
Keep Render auto-deploys off (the Blueprint already does this). Start the
Jenkins Pipeline with DEPLOY_RENDER selected and RENDER_SOURCE=git.
After publishing the image, Jenkins requests deployment of the exact Git
commit. Render builds the same Dockerfile.

Alternatively, create an image-backed Render service using a read-only
registry credential for the private GHCR package and DATABASE_URL.
Select RENDER_SOURCE=image to request deployment of the newly published
short-SHA image rather than a separate Docker build.

Jenkins confirms the deploy request was accepted; the Render dashboard reports
the actual deployment result. Keep Jenkins local. No need for a VM or to
change the GHCR package visibility.

## Persistence regression test

With the native binary built, set TEST_DATABASE_URL to an empty, disposable
PostgreSQL database and run:

    python3 test-persistence.py ./todo

The test creates a todo, rejects invalid input, stops and restarts the app,
then checks that the row and ID survive and a subsequent ID increases.
It also verifies that a Render process refuses to start without DATABASE_URL.
