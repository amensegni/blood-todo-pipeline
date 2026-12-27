#!/bin/sh
# Creates the ghcr-token credential and the blood-todo-pipeline Pipeline job
# through the Jenkins API, reading secrets from ../.env. Run after
# `docker compose up -d jenkins` and once Jenkins answers on port 8080.
set -eu
cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

JENKINS_URL="${JENKINS_URL:-http://127.0.0.1:8080}"
AUTH="$JENKINS_ADMIN_USER:$JENKINS_ADMIN_PASSWORD"
JAR=$(mktemp)
trap 'rm -f "$JAR"' EXIT

crumb_header=$(curl -s -c "$JAR" -b "$JAR" -u "$AUTH" "$JENKINS_URL/crumbIssuer/api/json" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["crumbRequestField"] + ":" + d["crumb"])')

# Credential: username/password stored by Jenkins, id ghcr-token.
# Delete first so reruns replace the secret instead of keeping the old one.
curl -s -c "$JAR" -b "$JAR" -u "$AUTH" -H "$crumb_header" -X POST \
  "$JENKINS_URL/credentials/store/system/domain/_/credential/ghcr-token/doDelete" \
  -o /dev/null || true
curl -s -c "$JAR" -b "$JAR" -u "$AUTH" -H "$crumb_header" -X POST \
  --data-urlencode "json=$(python3 -c 'import json,os; print(json.dumps({"": "0", "credentials": {"scope": "GLOBAL", "id": "ghcr-token", "username": os.environ["GHCR_USER"], "password": os.environ["GHCR_TOKEN"], "description": "GHCR push token from local .env", "$class": "com.cloudbees.plugins.credentials.impl.UsernamePasswordCredentialsImpl"}}))')" \
  "$JENKINS_URL/credentials/store/system/domain/_/createCredentials" \
  -o /dev/null -w 'credential ghcr-token: %{http_code}\n'

# Pipeline job built from this repo's Jenkinsfile.
JOB_XML=$(cat <<'EOF'
<?xml version='1.1' encoding='UTF-8'?>
<flow-definition plugin="workflow-job">
  <actions/>
  <definition class="org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition" plugin="workflow-cps">
    <scm class="hudson.plugins.git.GitSCM" plugin="git">
      <configVersion>2</configVersion>
      <userRemoteConfigs>
        <hudson.plugins.git.UserRemoteConfig>
          <url>https://github.com/amensegni/blood-todo-pipeline.git</url>
        </hudson.plugins.git.UserRemoteConfig>
      </userRemoteConfigs>
      <branches>
        <hudson.plugins.git.BranchSpec>
          <name>*/main</name>
        </hudson.plugins.git.BranchSpec>
      </branches>
      <doGenerateSubmoduleConfigurations>false</doGenerateSubmoduleConfigurations>
      <submoduleCfg class="empty-list"/>
      <extensions/>
    </scm>
    <scriptPath>Jenkinsfile</scriptPath>
    <lightweight>true</lightweight>
  </definition>
  <triggers/>
  <disabled>false</disabled>
</flow-definition>
EOF
)

if curl -s -c "$JAR" -b "$JAR" -u "$AUTH" "$JENKINS_URL/job/blood-todo-pipeline/api/json" -o /dev/null -w '%{http_code}' | grep -q '^200$'; then
  curl -s -c "$JAR" -b "$JAR" -u "$AUTH" -H "$crumb_header" -H 'Content-Type: application/xml' -X POST \
    --data-binary "$JOB_XML" "$JENKINS_URL/job/blood-todo-pipeline/config.xml" \
    -o /dev/null -w 'job blood-todo-pipeline updated: %{http_code}\n'
else
  curl -s -c "$JAR" -b "$JAR" -u "$AUTH" -H "$crumb_header" -H 'Content-Type: application/xml' -X POST \
    --data-binary "$JOB_XML" "$JENKINS_URL/createItem?name=blood-todo-pipeline" \
    -o /dev/null -w 'job blood-todo-pipeline created: %{http_code}\n'
fi
