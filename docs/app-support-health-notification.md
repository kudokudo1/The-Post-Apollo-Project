# App-support health notifications

Apollo Console's shared notification owner reports **evidence**, not a process action. Tomograph observes the last bounded policy state only; App Control / Apollo Console KILL retain the existing identity-bound process inspection and action owner.

## GTK portal pilot

- Read only the fixed `xdg-desktop-portal-gtk.service` user-unit state, PID/current invocation and matching recent timeout count (five minutes, bounded to 200).
- The Desktop portal's current Request leaf inventory is read without auto-starting the portal. Resolve at most eight unique senders using D-Bus PID, same-user process birth and executable revalidation. The pilot recognizes the exact installed ChatGPT executable; unidentified apps remain unlabelled. No raw journal messages, request paths/tokens, filenames, arbitrary executable paths, arguments or environments enter the notification/history or Tomograph.
- A warning requires an active service, at least two current-invocation recent timeouts, and at least one pending Desktop portal request. A concurrent pending request does **not** prove which backend or method caused the timeout, or that the requesting application itself is frozen. A zero-request readback can clear the pending incident but cannot prove responsiveness.
- A filtered journal follow wakes a coalesced probe at most once per 30 seconds. One initial read is allowed; during an outstanding incident, at most ten one-minute clearance checks run without another timeout. No steady-state periodic process polling, no retries of an unavailable watch, no automatic recovery. One warning and one pending-clearance event per incident; existing notification history rehydrates an outstanding typed warning.
- Notification destination is the existing Apollo Console KILL inspector only. Its raw PID/argv restart is **not** a systemd managed-unit restart. This pilot does not add a restart control, invoke a mutation, or transfer service authority.

Future supported services require an explicit fixed observation definition, bounded evidence and typed redaction contract. Nothing here accepts arbitrary unit names or commands.
