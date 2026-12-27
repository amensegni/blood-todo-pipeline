pipeline {
    agent any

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
            // The Dockerfile runs blood check, blood lint, blood test and blood build.
            steps {
                sh 'docker build -t ${IMAGE}:latest .'
            }
        }

        stage('Push to GHCR') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'ghcr-token', usernameVariable: 'GHCR_USER', passwordVariable: 'GHCR_TOKEN')]) {
                    sh '''
                        set -eu
                        SHORT_SHA=$(git rev-parse --short HEAD)
                        echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USER" --password-stdin
                        docker tag ${IMAGE}:latest ${IMAGE}:${SHORT_SHA}
                        docker push ${IMAGE}:latest
                        docker push ${IMAGE}:${SHORT_SHA}
                        docker logout ghcr.io
                    '''
                }
            }
        }

        stage('Deploy to EC2') {
            // TODO(phase-2): deploy to EC2 and point
            // blood-todo-pipeline.duckdns.org at it. Needs an AWS account,
            // AWS CLI credentials, and a DuckDNS token from the owner.
            // Skipped until those exist. See README.md, "Not done yet".
            when {
                expression { return false }
            }
            steps {
                echo 'Deploy stage is not implemented yet. See README.md TODO section.'
            }
        }
    }
}
