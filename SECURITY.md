# Security policy

## Supported versions

Security fixes are provided for the latest release. The current series is 0.11.x.

## Reporting a vulnerability

Please do not open a public issue for a security problem. Use GitHub's private
vulnerability reporting:

1. Open the repository's **Security** tab.
2. Choose **Report a vulnerability**.
3. Describe the issue, the affected version and the steps to reproduce it.

If private reporting is not available, open a minimal public issue asking for a
private contact channel; do not include exploit details or secrets.

## Scope

The widget is a local frontend for the `ccusage` CLI. It does not run a server,
does not make network requests and has no telemetry. Relevant reports include:

- command injection or unsafe command construction in the QML/JavaScript layer;
- path or environment handling in `install.sh`;
- leaks of local data through the widget UI or logs;
- supply-chain issues in the GitHub Actions workflows.

Problems inside ccusage itself, including its log parsing and pricing, should be
reported to the [ccusage project](https://github.com/ccusage/ccusage).

## Secrets

The repository contains no credentials. Do not include tokens, personal logs
or local data in issues, pull requests or test fixtures.
