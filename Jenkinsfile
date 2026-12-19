pipeline {

    agent any

    options {
        skipDefaultCheckout()
        timeout(time: 25, unit: 'MINUTES')
        disableConcurrentBuilds()
    }
    triggers {
        pollSCM('H/2 * * * *')
    }

    stages {

        stage('Checkout Code') {
            steps {
                echo 'Fetching source code from GitHub...'
                checkout scm

                echo 'Building Git commit...'
                sh 'git log -1 --oneline'
            }
        }
        stage('Secret Scanning - Gitleaks') {

            steps {

                echo 'Scanning Git history for exposed secrets...'

                sh '''
                    export PATH="/opt/homebrew/bin:$PATH"

                    gitleaks version

                    gitleaks git . --redact --no-banner
                '''
            }
        }

        stage('Verify Environment') {
            steps {
                echo 'Checking Java and Maven versions...'

                sh '''
                    export JAVA_HOME=$(/usr/libexec/java_home -v 17)
                    export PATH="$JAVA_HOME/bin:/opt/homebrew/bin:$PATH"

                    java -version
                    mvn -version
                '''
            }
        }

        stage('Build, Test and Coverage') {
            steps {
                echo 'Building application and checking coverage...'

                sh '''
                    export JAVA_HOME=$(/usr/libexec/java_home -v 17)
                    export PATH="$JAVA_HOME/bin:/opt/homebrew/bin:$PATH"

                    mvn -B clean verify
                '''
            }

            post {
                always {
                    junit 'target/surefire-reports/TEST-*.xml'
                }
            }
        }

        stage('Dependency Scanning - Trivy') {

            steps {

                echo 'Scanning application dependencies...'

                sh '''
                    export PATH="/opt/homebrew/bin:$PATH"

                    trivy --version

                    trivy fs --scanners vuln \\
                        --list-all-pkgs \\
                        --format json \\
                        --output target/trivy-report.json \\
                        pom.xml

                    jq -e 'any(.Results[]?; .Type == "pom" and (.Packages | length) > 1)' target/trivy-report.json

                    trivy convert --scanners vuln \\
                        --format table \\
                        --severity HIGH,CRITICAL \\
                        target/trivy-report.json

                    trivy convert --scanners vuln \\
                        --format table \\
                        --severity CRITICAL \\
                        --exit-code 10 \\
                        target/trivy-report.json
                '''
            }

            post {
                always {
                    archiveArtifacts(
                        artifacts: 'target/trivy-report.json',
                        allowEmptyArchive: true
                    )
                }
            }
        }
        
        stage('SonarQube Analysis') {

            environment {
                SONAR_TOKEN = credentials('sonarqube-token')
                SONAR_HOST_URL = 'http://127.0.0.1:9001'
            }

            steps {

                echo 'Running SonarQube static code analysis...'

                sh '''
                    export JAVA_HOME=/opt/homebrew/opt/openjdk@21
                    export PATH="$JAVA_HOME/bin:/opt/homebrew/bin:$PATH"

                    mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:5.5.0.6356:sonar \\
                        -Dsonar.projectKey=ShipShield \\
                        -Dsonar.projectName=ShipShield \\
                        -Dsonar.coverage.jacoco.xmlReportPaths=target/site/jacoco/jacoco.xml \\
                        -Dsonar.qualitygate.wait=true \\
                        -Dsonar.qualitygate.timeout=300
                '''
            }
        }

        stage('Docker Image Build') {

            steps {

                script {

                    env.IMAGE_TAG = sh(
                        script: 'git rev-parse --short=12 HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_NAME = "shipshield:${env.IMAGE_TAG}"

                    echo "Building Docker image: ${env.IMAGE_NAME}"
                }

                sh '''
                    export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"

                    docker --version

                    docker build --pull -t "$IMAGE_NAME" .

                    docker image inspect "$IMAGE_NAME" --format '{{.Id}}'
                '''
            }
        }
        stage('Docker Image Scanning - Trivy') {

            steps {

                echo 'Scanning Docker image for vulnerabilities...'

                sh '''
                    export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"

                    trivy image --image-src docker \\
                        --scanners vuln \\
                        --timeout 10m \\
                        --list-all-pkgs \\
                        --format json \\
                        --output target/trivy-image-report.json \\
                        "$IMAGE_NAME"

                    jq -e '
                        any(.Results[]?;
                            .Class == "os-pkgs"
                            and (.Packages | length) > 0)
                        and
                        any(.Results[]?;
                            .Type == "jar"
                            and (.Packages | length) > 0)
                    ' target/trivy-image-report.json

                    trivy convert --scanners vuln \\
                        --format table \\
                        --severity HIGH,CRITICAL \\
                        target/trivy-image-report.json

                    trivy convert --scanners vuln \\
                        --format table \\
                        --severity CRITICAL \\
                        --exit-code 10 \\
                        target/trivy-image-report.json
                '''
            }

            post {

                always {

                    archiveArtifacts(
                        artifacts: 'target/trivy-image-report.json',
                        allowEmptyArchive: true
                    )
                }
            }
        }

        stage('Archive Artifacts') {
            steps {
                echo 'Archiving JAR and coverage reports...'

                archiveArtifacts(
                    artifacts: 'target/*.jar, target/site/jacoco/**',
                    fingerprint: true
                )
            }
        }
    }

    post {

        success {
            echo 'ShipShield CI pipeline completed successfully!'
        }

        failure {
            echo 'ShipShield CI pipeline failed!'
        }
    }
}