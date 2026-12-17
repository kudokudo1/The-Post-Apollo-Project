import QtQuick

// Production composition: the existing inline owner is the only selectable
// backend. No environment flag, service injection or worker is wired here.
GitJournalClientCore {
    id: journalClient
    writerKind: "INLINE"
    writerComponent: Component {
        GitOperationJournalService {
            deferInitialLoad: true
            repositoryPath: journalClient.repositoryPath
        }
    }
}
