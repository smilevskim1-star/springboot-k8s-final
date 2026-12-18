// Task: check out the code, build the JAR, and push it to the Nexus server.
//
// Jenkins setup (once):
//   1. Manage Jenkins > Credentials > (global) > Add Credentials
//        Kind: Username with password, ID: nexus-credentials,
//        Username: admin, Password: <your Nexus admin password>
//   2. New Item > Pipeline > "Pipeline script from SCM" > Git >
//        your GitHub repo URL, branch */main, Script Path: Jenkinsfile
//
// Jenkins and Nexus both run in Minikube, so Jenkins reaches Nexus through the
// Kubernetes Service name "nexus" on port 8081.

pipeline {
    agent any

    environment {
        NEXUS_URL  = 'http://nexus:8081'
        NEXUS_REPO = 'maven-snapshots'   // built-in Nexus repo for -SNAPSHOT versions
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'git log -1 --oneline'
            }
        }

        stage('Test') {
            steps {
                sh 'chmod +x mvnw'
                sh './mvnw -B test'
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'target/surefire-reports/*.xml'
                }
            }
        }

        stage('Build JAR') {
            steps {
                sh './mvnw -B package -DskipTests'
                sh 'ls -lh target/*.jar'
            }
        }

        stage('Archive JAR') {
            steps {
                archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
            }
        }

        stage('Push to Nexus') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'nexus-credentials',
                                                  usernameVariable: 'NEXUS_USER',
                                                  passwordVariable: 'NEXUS_PASS')]) {
                    // Maven reads ${env.NEXUS_USER}/${env.NEXUS_PASS} itself, so the
                    // password is never written into the file or the build log.
                    writeFile file: 'nexus-settings.xml', text: '''<settings>
  <servers>
    <server>
      <id>nexus</id>
      <username>${env.NEXUS_USER}</username>
      <password>${env.NEXUS_PASS}</password>
    </server>
  </servers>
</settings>
'''
                    sh '''
                        ./mvnw -B -s nexus-settings.xml deploy -DskipTests \
                          -DaltDeploymentRepository=nexus::${NEXUS_URL}/repository/${NEXUS_REPO}/
                    '''
                }
            }
        }

        stage('Verify in Nexus') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'nexus-credentials',
                                                  usernameVariable: 'NEXUS_USER',
                                                  passwordVariable: 'NEXUS_PASS')]) {
                    sh '''
                        curl -fsS -u "$NEXUS_USER:$NEXUS_PASS" \
                          "${NEXUS_URL}/service/rest/v1/search?repository=${NEXUS_REPO}&name=springboot-k8s-final" \
                          | grep -o '"downloadUrl" : "[^"]*\\.jar"' || true
                    '''
                }
            }
        }
    }

    post {
        always {
            sh 'rm -f nexus-settings.xml'
        }
        success {
            echo "JAR published to ${NEXUS_URL}/#browse/browse:${NEXUS_REPO}"
        }
    }
}
