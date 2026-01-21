import Foundation

enum ChatRole: String, Codable {
    case user
    case system
}

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let role: ChatRole
    let text: String
    let timestamp: Date

    init(id: UUID = UUID(), role: ChatRole, text: String, timestamp: Date = Date()) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
    }
}

struct DecisionDraft {
    var title: String = ""
    var context: String = ""
    var options: String = ""
    var decision: String = ""
    var why: String = ""
    var tradeoffs: String = ""
    var followUps: String = ""
}

struct RoutineResult {
    let message: String
}
