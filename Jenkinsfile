pipeline {

    agent any

    options {
        skipDefaultCheckout()
        timeout(time: 15, unit: 'MINUTES')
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