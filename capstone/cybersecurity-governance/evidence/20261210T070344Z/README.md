# Security Evidence: December 10, 2026

We ran our evidence collection script on the shared VM using the k3d-team-5 cluster.

Before uploading our results to GitHub, we ran Gitleaks against the evidence folder to make sure we weren't exposing any sensitive information. The scan returned four findings, all of which were related to public GPG signing keys in our Trivy reports. After reviewing them, we determined that all four were false positives.

We also verified that our Gitleaks report didn't contain any exposed credential values.

These results are from our shared VM and don't reflect testing on our rebuilt local VM.
