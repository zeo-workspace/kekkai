# Security policy

kekkai is the sandbox Zeo starts its AI coding agents in: ai-jail plus a patch series. A flaw
in it can let an agent read or write outside its jail, so reports are welcome and handled
privately.

## Reporting a vulnerability

Use GitHub's **private vulnerability reporting** on this repository (Security tab →
*Report a vulnerability*). Please do not open a public issue for a security report.
Include the version (`kekkai --version`), the command line or the Zeo settings that start the
jail, a reproduction and the impact. Expect an acknowledgement within a few days.

A flaw that is also in upstream ai-jail (akitaonrails/ai-jail), outside this series' patches,
is reported upstream too; say whether you have already done so.

## Supported versions

Only the latest release is supported; fixes are not backported.

## What kekkai guards, and what it does not

It confines a process with bubblewrap: the folders it may write, the hosts it may reach, the
resources it may use, and -- with `--mask-host` -- how much of the host it can see (an
allow-listed `/sys`, emptied `/proc/{modules,devices,misc,driver}`, a synthetic CPU and memory
view, a kernel release of its own with `--syscall-view`). It hides; it does not make the host
unknowable: `/proc/self/mountinfo` still names the devices behind the writable folders, and a
process can measure timing and CPU features. It does not defend against a kernel exploit, and
`--gpu` deliberately re-exposes the GPU's devices and their sysfs entries.

## Supply chain

The series applies to a pinned upstream tag (`upstream`); the Gentoo ebuild builds from that
tag's crate set with `Cargo.lock` and verifies every distfile through its Manifest. Changes are
checked locally (`scripts/selftest.sh`, `scripts/verify.sh`, `scripts/check-sync.sh`,
`cargo clippy`, `cargo audit`, `gitleaks`); there is no CI yet, so those results are the
maintainer's local runs.
