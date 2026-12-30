# Post Apollo dependency setup
This is the first shared setup inventory, not a complete desktop installer.
Currently it admits Soul ISS on Fedora 44 (mutable or Atomic/Silverblue).
The package is Fedora's signed `python3-sgp4`; the system interpreter used by
Soul must import SGP4, rather than assuming a package name means readiness.

From the Post Apollo checkout after obtaining this source:
```sh
/usr/bin/python3 -I scripts/setup/dependencies.py --check
/usr/bin/python3 -I scripts/setup/dependencies.py --plan
/usr/bin/python3 -I scripts/setup/dependencies.py --launch
```
The default check enumerates the manifest. One-click setup is also available
beside the ISS tracker in both Canvas and Workspace settings. It opens the
same explicit package review in Foot; the user types INSTALL and reviews the
OS transaction. The CLI alternative is `--install soul-iss` in a terminal.

Mutable Fedora uses trusted PackageKit or Polkit/DNF5. Atomic Fedora stages a
normal rpm-ostree deployment only when there is no conflicting pending
deployment. It does not reboot or modify the running deployment; approval of
a later reboot remains separate. After activation, re-open the setup/check or
press Retry GP. A transaction success is not runtime readiness until the
system import succeeds. Updating repository source alone won't install the RPM.

No auto sudo, pip, arbitrary downloads, background package changes, auto reboot,
or non-Fedora installation route. Other dependencies/distributions need their
own verified manifest entries and reviewed policy.
