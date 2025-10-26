# Reflections

## If I Had More Time

Taking this platform to production would require additional security layers. AWS WAF would protect against common web exploits, while mutual TLS between services would ensure encrypted communication. Network flow logs and SIEM integration would enable security analysis and threat detection. For API key management, production systems should dynamically inject credentials from AWS Secrets Manager at container startup rather than baking them into Docker images, using entrypoint scripts to template configuration files with fetched secrets. If there would be multiple entities using the API, which is most likely, a key per entity would be a better approach than a single key for all entities.

Moving to Kubernetes would unlock sophisticated deployment patterns. Helm or Kustomize for deployment management, OPA Gatekeeper for policy enforcement, ExternalDNS for automated DNS management, cert-manager for TLS certificates, and SOPS for encrypting secrets both in Git and as Kubernetes Secret resources.

A comprehensive CI/CD pipeline with ArgoCD would enable GitOps-driven deployments. Workload identity federation would eliminate long-lived credentials, while multi-environment promotion workflows would enable progressive rollouts with automated testing gates.

Testing would include Trivy for container vulnerability scanning, OWASP ZAP for API security testing, and k6 for load testing to validate performance and establish SLOs.

For observability, I prefer the open source stack of Grafana, Prometheus, and Loki over CloudWatch for vendor independence and richer capabilities. HashiCorp Vault with its policy framework offers superior secrets management compared to AWS Secrets Manager.

I would use a remote tf state storage, not that it takes a lot of time to setup, I just decided to skip it for this assignment.

## AI Coding Assistance

I used Claude to accelerate development, which was valuable for scaffolding Terraform modules, generating documentation, and integrating security best practices. However, all generated code required careful review, especially security-critical configurations. The most effective approach was treating AI as a pair programmer for initial drafts while applying human oversight for security, testing, and validation. This reduced development time by approximately 60-70% while maintaining quality standards.
