pipeline {
  agent {
    kubernetes {
      yaml '''
        apiVersion: v1
        kind: Pod
        metadata:
          labels:
            app: jenkins-kaniko
        spec:
          serviceAccountName: jenkins-sa
          containers:
            - name: kaniko
              image: ghcr.io/osscontainertools/kaniko:v1.28.5-debug
              command: ["sleep"]
              args: ["99d"]
              resources:
                requests:
                  cpu: 250m
                  memory: 512Mi
                limits:
                  memory: 2Gi
            - name: git
              image: alpine/git:2.54.0
              command: ["sleep"]
              args: ["99d"]
              resources:
                requests:
                  cpu: 20m
                  memory: 64Mi
      '''
    }
  }

  // Перевірка нових комітів у гілці кожні дві хвилини.
  triggers {
    pollSCM('H/2 * * * *')
  }

  options {
    disableConcurrentBuilds()
    timeout(time: 20, unit: 'MINUTES')
  }

  // ECR_REPOSITORY_URL і GITOPS_REPO_URL задає Terraform у налаштуваннях Jenkins.
  environment {
    IMAGE_TAG    = "v1.0.${BUILD_NUMBER}"
    CHART_VALUES = 'charts/django-app/values.yaml'
    COMMIT_NAME  = 'jenkins'
    COMMIT_EMAIL = 'jenkins@localhost'
  }

  stages {
    stage('Build & Push Docker Image') {
      steps {
        container('kaniko') {
          sh '''
            /kaniko/executor --context "$WORKSPACE/django" --dockerfile "$WORKSPACE/django/Dockerfile" --destination "$ECR_REPOSITORY_URL:$IMAGE_TAG"
          '''
        }
      }
    }

    stage('Update Chart Tag in Git') {
      steps {
        container('git') {
          withCredentials([usernamePassword(credentialsId: 'github-token', usernameVariable: 'GIT_USERNAME', passwordVariable: 'GIT_PAT')]) {
            sh '''
              set -eu
              git config --global user.name "$COMMIT_NAME"
              git config --global user.email "$COMMIT_EMAIL"
              git config --global credential.helper '!f() { echo "username=$GIT_USERNAME"; echo "password=$GIT_PAT"; }; f'

              git clone --depth 1 --branch main "$GITOPS_REPO_URL" gitops
              cd gitops
              sed -i "s|^  tag: .*|  tag: $IMAGE_TAG|" "$CHART_VALUES"

              if git diff --quiet; then
                echo "У чарті вже вказано тег $IMAGE_TAG"
                exit 0
              fi

              git add "$CHART_VALUES"
              git commit -m "Update image tag to $IMAGE_TAG"
              git push origin main
            '''
          }
        }
      }
    }
  }
}
