# ShipShield verification · 19 December 2026

The local Kind cluster ran Kubernetes v1.35.5. The published image came from ShipShield-CI build **#19**, revision `dceb86ac4bae`. A separate, temporary Jenkins instance validated the full declarative pipeline and ran the build, tests, manifest scan, archiving and deployment stages against that release. This check reused the published image and skipped SCM, SonarQube, dependency and image scans, and publication in the temporary job.

## Results

| Check | Observed result |
| --- | --- |
| Maven and JaCoCo | 10 passed, 0 skipped, 19 of 22 lines covered (86.4%) |
| Quality gate exercise | Raising the minimum to 90% blocked the build. Restoring 80% passed. |
| Secret detection exercise | A synthetic credential in the earlier Jenkins replay was blocked by Gitleaks. |
| Trivy image archive, build #19 | 0 critical, 0 high, 72 medium, 15 low at scan time |
| Trivy Kubernetes scan | No high or critical findings. Each environment had two medium findings for workload modification permissions and trusted registry configuration. |
| Deployment identity | Both accounts could patch their own ShipShield Deployment. Cross-namespace patches, patches to another deployment and direct Secret reads were denied. The script rejected the owner identity. |
| Staging and production | 1/1 and 2/2 ready. All three running containers reported the same image digest. |
| Rolling update | 29 of 29 sampled production readiness checks passed during the move from `5117307a0871` to `dceb86ac4bae`. This measures the sampled interval only. |
| Negative tests | Missing and mismatched staging verification records blocked promotion. The smoke test rejected an incorrect version. |
| Rollback | A one-second timeout interrupted the test revision before the five-second minimum readiness window. The script failed the release, restored the exact previous template and verified the API. |
| Self-healing | The staging Deployment replaced a deleted Pod. The new Pod passed all three checks. |

## Selected console output

Local Jenkins validation run using the published release

```text
[INFO] Tests run: 10, Failures: 0, Errors: 0, Skipped: 0
[INFO] All coverage checks have been met.
[INFO] BUILD SUCCESS
Deploying dceb86ac4bae to staging from docker.io/sudhanshukarban/shipshield@sha256:7b0d42830b72ad1507f65a911dfc6ca982120d2606af0304b83b962411299cd8
deployment "shipshield" successfully rolled out
staging smoke passed: ready, version=dceb86ac4bae, orders API returned an array
Deploying dceb86ac4bae to production from docker.io/sudhanshukarban/shipshield@sha256:7b0d42830b72ad1507f65a911dfc6ca982120d2606af0304b83b962411299cd8
deployment "shipshield" successfully rolled out
production smoke passed: ready, version=dceb86ac4bae, orders API returned an array
Finished: SUCCESS
```

Staging recovery drill

```text
staging smoke passed: ready, version=dceb86ac4bae, orders API returned an array
error: timed out waiting for the condition
staging verification failed for 000000000000
Restoring dceb86ac4bae in staging
staging smoke passed: ready, version=dceb86ac4bae, orders API returned an array
Rollback verified in staging
pod/shipshield-59fddb4844-jf9h2 condition met
staging smoke passed: ready, version=dceb86ac4bae, orders API returned an array
Self-healing verified in staging: shipshield-59fddb4844-x8jjh -> shipshield-59fddb4844-jf9h2
```

## Revisit the design

1. Run `./scripts/status.sh`. Follow the request from a Service to a ready Pod in [the Deployment](../k8s/app/deployment.yaml).
2. Read [the Jenkinsfile](../Jenkinsfile) from image publication through promotion. The tag identifies the commit, the digest identifies the published image, and the version endpoint reports the configured revision.
3. Trace the failure branch in [deploy.sh](../scripts/deploy.sh). Jenkins controls rollback after a release failure. Kubernetes independently replaces a missing Pod to maintain the replica count.
4. For evidence from a future run, open the Jenkins build's Tests and Artifacts pages. Compare `release.json`, `staging-verified.json` and `production-verified.json`. Inspect the JaCoCo HTML and Trivy JSON reports for the same build.

## Résumé example

- Built a Jenkins DevSecOps pipeline for a Spring Boot API with an 80% JaCoCo coverage gate, SonarQube analysis, Gitleaks and Trivy scans.
- Automated digest-based promotion across two Kubernetes namespaces on Kind and verified rolling updates, rollback after a failed release and automatic Pod replacement.
