# GitW G10c lifecycle trace

Opt-in development diagnostic: POST_APOLLO_GIT_LIFECYCLE_TRACE=1 at process launch. Default off. No additional timer, subprocess, cache, or window mapping change. Use existing approved restart procedure only with operator consent. No production retirement activation is authorized.

Logs use GITW_LIFECYCLE, sequence number, wall-clock epoch milliseconds, fixed page and event labels. Menu handler entry/return delimit synchronous handler work, not the original input event. Construction entry/return surround synchronous Loader.active assignment; loader-loaded marks callback entry; restore-return marks return from state restoration, not proof of successful restoration. Retire-enter/return surround deactivation; item=false means the loader no longer exposes an item, not proof of final QObject destruction, GPU release or allocator reclamation.

Correlate wallMs with the existing memory observer tsMs within the same shell session. Clock adjustments can invalidate elapsed calculations. Sequence numbers establish emission order, not ordering of all bindings. Some loader events may precede menu handler entry. No repository path, file content, user text or service payload is logged. Actual first presented frame and native teardown remain separate qualification tasks.
