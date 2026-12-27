FROM jenkins/jenkins:lts

# Configuration as Code, so the admin user and the GHCR credential come from
# the gitignored .env file at container start instead of manual UI setup.
RUN jenkins-plugin-cli --plugins configuration-as-code:latest
