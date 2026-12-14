# TASKS R3p.6c // One-shot production startup selection

## IMPLEMENTATION
The standalone startup probe inspects only filesystem metadata for the current user's administrator activation record and migrated layout. A positive legacy result requires both absent. Incomplete layout, malformed activation metadata, unavailable paths and failed probes do not authorize JSON. A release installed for another user does not select SQLite. Resolve the data directory for Fedora Silverblue's /home alias; do not follow links in the administrator trust chain. The one-shot QML gate defaults to CHECKING, joins process exit and stdout completion using the existing lifecycle helper, validates the bounded response, and closes on timeout. Selection does not authorize writes.

## HOW TO USE
Source-only component, not mounted in the singleton yet. No live installation, migration, activation or restart.

## VERIFY
Disposable installed-host workflow adds actual unprivileged CLI checks and filesystem cases for clean legacy, installed release only, partial migration, activation plus layout, malformed activation metadata, symbolic links, Silverblue-style data alias, and untrusted directory. CI pending. QML lifecycle integration and actual production provider still require native qualification.

## WATCH OUT FOR
The positive legacy decision is a startup observation, not an OS-wide freeze or ongoing monitor. All legacy shells must remain closed during migration and activation; reverting old application code or deliberately removing all transition artifacts is outside the cooperating-writer guarantee. Activation content/identity is independently checked by the installed host, not this selector. Existing singleton remains hard-disabled until integration with the production provider. Do not deploy.

## NEXT
Mount gate and installed-host adapter together, bind the selected data directory and exact review identity, keep the legacy FileView closed while checking/blocked/SQLite, qualify the actual native startup and recovery interface. Then request live deployment approval.
