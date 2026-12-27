# blood-todo-pipeline

A tiny todo web app written in Blood (0.0.23), built into a Docker image,
and pushed to GHCR by a Jenkins pipeline running in Docker on this machine.
The Blood server serves the page at `GET /` itself. Frontend choice: one
self-contained HTML page with plain inline JavaScript, no frontend build
step and no separate frontend server. shortcut: the page is a single
embedded string in `main.blood`, and there is no done toggle or delete
because the API has no update or delete endpoint yet. Upgrade both when the
app needs them.

Todos live in memory only. There is no database. Restarting the app clears
every todo. That is deliberate for this phase.

## Run it locally

With Docker:

```sh
docker build -t blood-todo-pipeline:local .
docker run --rm -p 18080:8080 blood-todo-pipeline:local
```

Then, from another terminal:

```sh
curl http://127.0.0.1:18080/
curl -X POST -H 'content-type: application/json' \
  -d '{"title":"milk"}' http://127.0.0.1:18080/todos
curl http://127.0.0.1:18080/todos
```

Without Docker, with Blood 0.0.23 installed (`~/.blood/bin` on PATH) and
Clang 16 or newer:

```sh
blood pkg fetch
blood check && blood lint && blood test
blood build -o ./todo && ./todo
```

The server binds `0.0.0.0:8080`. State is one in-memory list behind a mutex,
with ids from a counter starting at 1. A POST body that is not JSON with a
non-empty `title` gets a 400 response and changes nothing.

## API

| Request | Response |
|---|---|
| `GET /` | 200, `text/html` todo page (heading, add form, list, empty state). Inline JS loads `/todos`, renders titles with `textContent`, and posts new todos without a reload |
| `GET /todos` | 200, JSON array of `{id, title, done}` |
| `POST /todos` with `{"title": "..."}` | 201, the created todo as JSON |
| `POST /todos` with any other body | 400, plain text |

## How the pipeline works

`docker-compose.yml` at the repo root runs two services. The `app` service
is this API, on host port 18080. The `jenkins` service is Jenkins on host
port 8080. `jenkins/casc.yaml` creates the admin user, and
`jenkins/setup.sh` then creates the `ghcr-token` credential and the Pipeline
job through the Jenkins API. Its admin password and its GHCR token come from
a local `.env` file that is gitignored. Copy `.env.example` to `.env` and
fill it in. Nothing secret is committed.

The Jenkins job is a Pipeline job built from the `Jenkinsfile` in this repo.
Each build does four things. It checks out this repo. It runs
`docker build`, and the Dockerfile runs `blood check`, `blood lint`,
`blood test`, and `blood build` inside the builder stage, so a red test
fails the build. It logs in to GHCR with the `ghcr-token` credential and
pushes `ghcr.io/amensegni/blood-todo-pipeline:latest` plus a tag with the
short git SHA. The last stage, deploy, is present but disabled.

Jenkins mounts the host Docker socket, so pipeline builds use this machine's
Docker daemon. That is local development convenience. Do not expose this
Jenkins to a public network.

## Not done yet

Phase 2 is the EC2 deploy stage. It still needs, from the repo owner:

- An AWS account, with AWS CLI credentials Jenkins can use.
- The DuckDNS name `blood-todo-pipeline.duckdns.org` created, with its
  token stored in Jenkins credentials (never in git).
- The deploy stage in the `Jenkinsfile` enabled. It is currently skipped,
  with a TODO comment at the stage.

No EC2 instance has been created in phase 1 and no AWS resources are assumed
anywhere in this repo.

## Layout

- `main.blood` is the whole app. The `TodoApp` layer holds the in-memory
  store. Tests for the id counter and the body parser sit at the bottom.
- `package.blood` declares the `http` dependency and the caps it needs.
- `Dockerfile` is a two-stage build. The builder verifies the Blood 0.0.23
  release archive against `SHA256SUMS.txt`, runs check, lint, test, and
  build, and the runtime stage is slim Debian with only the binary, running
  as a non-root user.
- `jenkins/casc.yaml` is the Jenkins Configuration as Code file.
