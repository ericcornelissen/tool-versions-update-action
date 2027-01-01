<!-- SPDX-License-Identifier: CC0-1.0 -->

# Security Policy

All security issues in the _Tool Versions Update Action_ should be reported
publicly as bugs. Private reports will be made public by the maintainers after
7 days with best-effort attribution. Nevertheless, we will acknowledge security
audits and publish vulnerability advisories for legitimate vulnerabilities.

This document should be considered expired after 2027-06-01. If you are reading
this after that date, try to find an up-to-date version in the official source
repository.

## Supported Versions

The table below shows which versions of the project are currently supported with
security updates.

| Version | End-of-life |
| ------: | :---------- |
|   2.x.x | -           |
|   1.x.x | 2026-01-01  |
|   0.x.x | 2024-01-15  |

## Threat Model

The action considers the GitHub Actions runner, Bash, `asdf`, any default and
user-specified `asdf` plugins, and any third-party GitHub Action used to be
trusted. All external inputs, including from the workflow and the target
repository, are considered untrusted. Any violation of confidentiality,
integrity, or availability is considered a security issue.

The project considers the GitHub infrastructure and all project maintainers to
be trusted. Any action that is performed on the repository by any other GitHub
user is considered untrusted.

## Advisories

An advisory will be created only if a vulnerability affects at least one
released version of the project. The affected version range of an advisory
will by default include all unsupported versions of the project at the time of
disclosure.

All advisories are listed in the table below, ordered most to least recent by
publication date.

| ID               | Date       | Affected version(s) | Patched version(s) | Credit |
| :--------------- | :--------- | :------------------ | :----------------- | :----- |
| -                | -          | -                   | -                  | -      |

## Acknowledgments

If you conduct a security audit of this project we would like to acknowledge it.
If you found a security issue, you will be credited in the advisory. If you find
nothing but the audit report is publicly available we will acknowledge it too.

We would like to publicly thank the following reporters:

- _None yet_
