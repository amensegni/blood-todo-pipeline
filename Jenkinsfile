pipeline {
    agent any

    parameters {
        booleanParam(name: 'DEPLOY_RENDER', defaultValue: false, description: 'Deploy after publishing, once the Render hook is configured')
        choice(name: 'RENDER_SOURCE', choices: ['git', 'image'], description: 'Git Dockerfile or prebuilt GHCR image')
    }

    environment {
        IMAGE = "ghcr.io/amensegni/blood-todo-pipeline"
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Check, test and build') {
            steps {
                sh 'docker build -t ${IMAGE}:latest .'
            }
        }

        stage('Push to GHCR') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'ghcr-token', usernameVariable: 'GHCR_USER', passwordVariable: 'GHCR_TOKEN')]) {
                    sh '''
                        set +x
                        set -eu
                        SHORT_SHA=$(git rev-parse --short HEAD)
                        echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USER" --password-stdin
                        trap 'docker logout ghcr.io >/dev/null 2>&1 || true' EXIT
                        docker tag ${IMAGE}:latest ${IMAGE}:${SHORT_SHA}
                        docker push ${IMAGE}:latest
                        docker push ${IMAGE}:${SHORT_SHA}
                    '''
                }
            }
        }

        stage('Deploy to Render') {
            when {
                expression { return params.DEPLOY_RENDER }
            }
            steps {
                withCredentials([string(credentialsId: 'render-deploy-hook', variable: 'RENDER_DEPLOY_HOOK')]) {
                    sh '''
                        set +x
                        set -eu
                        if [ "$RENDER_SOURCE" = image ]; then
                            SHORT_SHA=$(git rev-parse --short HEAD)
                            curl -fsS --max-time 30 --get --data-urlencode "imgURL=$IMAGE:$SHORT_SHA" "$RENDER_DEPLOY_HOOK" -o /dev/null
                        else
                            COMMIT=$(git rev-parse HEAD)
                            curl -fsS --max-time 30 --get --data-urlencode "ref=$COMMIT" "$RENDER_DEPLOY_HOOK" -o /dev/null
                        fi
                        echo 'Render accepted the deployment request; check the deployment status on Render.'
                    '''
                }
            }
        }
    }
}
