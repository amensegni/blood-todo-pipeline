FROM jenkins/jenkins:lts

# Pipeline steps run `docker build` and `docker push` against the host
# daemon through the mounted socket, so the controller needs the CLI.
COPY --from=docker:cli /usr/local/bin/docker /usr/local/bin/docker

# The base image ships almost no plugins. Add Configuration as Code for the
# admin user, the Pipeline plugins for the Jenkinsfile, git for checkout,
# and credentials-binding for the withCredentials step.
RUN jenkins-plugin-cli --plugins \
        configuration-as-code:latest \
        workflow-aggregator:latest \
        git:latest \
        credentials-binding:latest
