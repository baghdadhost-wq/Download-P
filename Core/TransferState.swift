/// Raw values are shared by the on-disk manifest and the public jobs API.
public enum TransferState: String, Codable, CaseIterable {
    case queued, running, paused, failed, done

    public mutating func move(to destination: Self) -> Bool {
        switch (self, destination) {
        case (.queued, .running), (.queued, .paused),
             (.running, .paused), (.running, .failed), (.running, .done),
             (.failed, .queued), (.paused, .queued):
            self = destination
            return true
        default:
            return false
        }
    }
}
