import Foundation
import Combine

final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published var showDecisionSheet: Bool = false
    @Published var decisionDraft: DecisionDraft = DecisionDraft()

    private let routines = FileRoutines.shared
    private var cancellables = Set<AnyCancellable>()

    init() {
        messages = routines.loadChatHistory()
        routines.ensureBaseFoldersIfPossible()

        $messages
            .dropFirst()
            .sink { [weak self] updated in
                self?.routines.saveChatHistory(updated)
            }
            .store(in: &cancellables)
    }

    func sendCurrentInput() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        inputText = ""
        appendMessage(role: .user, text: trimmed)
        handleCommand(for: trimmed)
    }

    func handleQuickAction(_ action: String) {
        switch action {
        case "Prep Person":
            inputText = "prep for "
        case "Dump Note":
            inputText = ""
        default:
            inputText = action
            sendCurrentInput()
        }
    }

    func saveDecision() {
        let result = routines.saveDecision(decisionDraft)
        appendMessage(role: .system, text: result.message)
        decisionDraft = DecisionDraft()
        showDecisionSheet = false
    }

    func cancelDecision() {
        decisionDraft = DecisionDraft()
        showDecisionSheet = false
    }

    private func handleCommand(for text: String) {
        let lower = text.lowercased()

        if lower.contains("good morning") {
            let result = routines.goodMorning()
            appendMessage(role: .system, text: result.message)
            return
        }

        if lower.contains("log decision") {
            appendMessage(role: .system, text: "Opening decision sheet...")
            showDecisionSheet = true
            return
        }

        if let name = extractPrepName(from: text) {
            let result = routines.prepPerson(name: name)
            appendMessage(role: .system, text: result.message)
            return
        }

        let result = routines.dumpNote(text)
        appendMessage(role: .system, text: result.message)
    }

    private func extractPrepName(from text: String) -> String? {
        let lower = text.lowercased()
        let token = "prep for "
        guard let range = lower.range(of: token) else { return nil }
        let startIndex = range.upperBound
        let suffix = text[startIndex...]
        let name = suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private func appendMessage(role: ChatRole, text: String) {
        let message = ChatMessage(role: role, text: text)
        messages.append(message)
    }
}

private extension FileRoutines {
    func ensureBaseFoldersIfPossible() {
        do {
            try ensureBaseFolders()
        } catch {
            // Errors surface when routines run; keep launch resilient.
        }
    }
}
