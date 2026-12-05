# Security policy

## Reporting a vulnerability

Report vulnerabilities privately through GitHub: open the repository's **Security** tab and choose **Report a vulnerability**. Please do not open a public issue.

You should get a reply within a week. Fixes go into the latest release only.

## What Gauge does and does not do

- No network access and no telemetry.
- Runs as your user: no root, no privileged helper, no kernel extension.
- Reads hardware sensors through Mach, IOKit, IOReport, and the AppleSMC. It never writes to the SMC and has no fan control.
- Stores only its own settings in `UserDefaults`.
