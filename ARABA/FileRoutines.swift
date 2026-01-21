import Foundation

enum FileRoutineError: LocalizedError {
    case permissionDenied(String)
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied(let message):
            return "File permission error: \(message)"
        case .failed(let message):
            return message
        }
    }
}

final class FileRoutines {
    static let shared = FileRoutines()

    private let fileManager = FileManager.default
    private let rootURL: URL

    private init() {
        rootURL = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents")
            .appendingPathComponent("ARABA_OS")
    }

    var chatHistoryURL: URL {
        rootURL.appendingPathComponent("system").appendingPathComponent("chat_history.json")
    }

    func ensureBaseFolders() throws {
        let folders = [
            "inbox/dumps",
            "inbox/transcripts",
            "daily",
            "actions",
            "decisions",
            "people",
            "projects",
            "receipts",
            "system"
        ]

        for folder in folders {
            let url = rootURL.appendingPathComponent(folder)
            do {
                try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            } catch {
                throw FileRoutineError.permissionDenied("Unable to create \(url.path)")
            }
        }
    }

    func goodMorning() -> RoutineResult {
        do {
            try ensureBaseFolders()
            let openItemsURL = rootURL.appendingPathComponent("actions/open.md")
            let openItems = (try? String(contentsOf: openItemsURL))?
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty } ?? []
            let topFive = Array(openItems.prefix(5))

            let today = Date()
            let dateString = Self.dateFormatter.string(from: today)
            let dailyURL = rootURL.appendingPathComponent("daily/\(dateString).md")

            var content = "# Daily Brief (\(dateString))\n"
            content += "## Focus\n\n"
            content += "## Don't-do\n\n"
            content += "## Family touchpoint\n\n"
            content += "## Money move\n\n"
            content += "## Bible app move\n\n"
            content += "## Content move\n\n"
            content += "## Open items (Top 5)\n"
            if topFive.isEmpty {
                content += "- (none)\n"
            } else {
                content += topFive.map { "- \($0)" }.joined(separator: "\n")
                content += "\n"
            }

            try content.write(to: dailyURL, atomically: true, encoding: .utf8)
            let preview = Self.previewLines(from: dailyURL, maxLines: 10)
            let response = "Daily brief updated: daily/\(dateString).md (\(topFive.count) open items pulled).\n\nPreview:\n\(preview)"
            return RoutineResult(message: response)
        } catch {
            return RoutineResult(message: friendlyError(error))
        }
    }

    func dumpNote(_ text: String) -> RoutineResult {
        do {
            try ensureBaseFolders()
            let today = Date()
            let dateString = Self.dateFormatter.string(from: today)
            let timeString = Self.timeFormatter.string(from: today)
            let dumpURL = rootURL.appendingPathComponent("inbox/dumps/\(dateString).md")

            let entry = "\n- [\(timeString)] \(text)\n"
            if fileManager.fileExists(atPath: dumpURL.path) {
                let handle = try FileHandle(forWritingTo: dumpURL)
                try handle.seekToEnd()
                if let data = entry.data(using: .utf8) {
                    try handle.write(contentsOf: data)
                }
                try handle.close()
            } else {
                let content = "# Dump \(dateString)\n" + entry
                try content.write(to: dumpURL, atomically: true, encoding: .utf8)
            }

            let preview = Self.previewLines(from: dumpURL, maxLines: 10)
            let response = "Saved note to inbox/dumps/\(dateString).md\n\nPreview:\n\(preview)"
            return RoutineResult(message: response)
        } catch {
            return RoutineResult(message: friendlyError(error))
        }
    }

    func saveDecision(_ draft: DecisionDraft) -> RoutineResult {
        do {
            try ensureBaseFolders()
            let dateString = Self.dateFormatter.string(from: Date())
            let slug = Self.slugify(draft.title)
            let filename = "\(dateString)-\(slug).md"
            let decisionURL = rootURL.appendingPathComponent("decisions/\(filename)")

            var content = "# \(draft.title.isEmpty ? "Decision" : draft.title)\n"
            content += "## Context\n\(draft.context)\n\n"
            content += "## Options\n\(draft.options)\n\n"
            content += "## Decision\n\(draft.decision)\n\n"
            content += "## Why\n\(draft.why)\n\n"
            content += "## Tradeoffs\n\(draft.tradeoffs)\n\n"
            content += "## Follow-ups\n\(draft.followUps)\n"

            try content.write(to: decisionURL, atomically: true, encoding: .utf8)
            let preview = Self.previewLines(from: decisionURL, maxLines: 10)
            let response = "Decision logged: decisions/\(filename)\n\nPreview:\n\(preview)"
            return RoutineResult(message: response)
        } catch {
            return RoutineResult(message: friendlyError(error))
        }
    }

    func prepPerson(name rawName: String) -> RoutineResult {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return RoutineResult(message: "Prep person failed: name was empty.")
        }

        do {
            try ensureBaseFolders()

            let peopleURL = rootURL.appendingPathComponent("people/\(name).md")
            if !fileManager.fileExists(atPath: peopleURL.path) {
                let skeleton = "# \(name)\n\n## Context\n\n## Notes\n\n## Links\n"
                try skeleton.write(to: peopleURL, atomically: true, encoding: .utf8)
            }

            let recentDaily = recentFiles(in: rootURL.appendingPathComponent("daily"), limit: 7)
            let recentDumps = recentFiles(in: rootURL.appendingPathComponent("inbox/dumps"), limit: 7)

            let mentions = (recentDaily + recentDumps).flatMap { fileURL -> [String] in
                guard let text = try? String(contentsOf: fileURL) else { return [] }
                let lines = text.components(separatedBy: .newlines)
                let matches = lines.filter { $0.range(of: name, options: .caseInsensitive) != nil }
                return matches.map { "\(fileURL.lastPathComponent): \($0.trimmingCharacters(in: .whitespaces))" }
            }

            let openItemsURL = rootURL.appendingPathComponent("actions/open.md")
            let openItemsText = (try? String(contentsOf: openItemsURL)) ?? ""
            let openItemLines = openItemsText
                .components(separatedBy: .newlines)
                .filter { $0.range(of: name, options: .caseInsensitive) != nil }

            let dateString = Self.dateFormatter.string(from: Date())
            let prepFilename = "\(dateString) - prep \(name).md"
            let prepURL = rootURL.appendingPathComponent("inbox/dumps/\(prepFilename)")

            var content = "# Prep: \(name)\n\n"
            content += "## Recent mentions\n"
            if mentions.isEmpty {
                content += "- (none found)\n"
            } else {
                content += mentions.map { "> \($0)" }.joined(separator: "\n")
                content += "\n"
            }
            content += "\n## Related open items\n"
            if openItemLines.isEmpty {
                content += "- (none found)\n"
            } else {
                content += openItemLines.map { "- \($0.trimmingCharacters(in: .whitespaces))" }.joined(separator: "\n")
                content += "\n"
            }
            content += "\n## Suggested talking points\n- \n- \n- \n"

            try content.write(to: prepURL, atomically: true, encoding: .utf8)
            let preview = Self.previewLines(from: prepURL, maxLines: 10)
            let response = "Prep note created: inbox/dumps/\(prepFilename)\n\nPreview:\n\(preview)"
            return RoutineResult(message: response)
        } catch {
            return RoutineResult(message: friendlyError(error))
        }
    }

    func loadChatHistory() -> [ChatMessage] {
        do {
            let data = try Data(contentsOf: chatHistoryURL)
            return try JSONDecoder().decode([ChatMessage].self, from: data)
        } catch {
            return []
        }
    }

    func saveChatHistory(_ messages: [ChatMessage]) {
        do {
            try ensureBaseFolders()
            let data = try JSONEncoder().encode(messages)
            try data.write(to: chatHistoryURL)
        } catch {
            // Best-effort persistence; surface error in UI where needed.
        }
    }

    private func recentFiles(in folder: URL, limit: Int) -> [URL] {
        guard let files = try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            return []
        }
        let sorted = files.sorted { $0.lastPathComponent > $1.lastPathComponent }
        return Array(sorted.prefix(limit))
    }

    private static func previewLines(from url: URL, maxLines: Int) -> String {
        guard let text = try? String(contentsOf: url) else {
            return "(unable to read preview)"
        }
        let lines = text.components(separatedBy: .newlines)
        let preview = lines.prefix(maxLines).joined(separator: "\n")
        return preview.isEmpty ? "(empty)" : preview
    }

    private static func slugify(_ text: String) -> String {
        let lower = text.lowercased()
        let allowed = lower.map { char -> Character in
            if char.isLetter || char.isNumber { return char }
            if char == " " || char == "-" { return "-" }
            return "-"
        }
        var collapsed = String(allowed)
        while collapsed.contains("--") {
            collapsed = collapsed.replacingOccurrences(of: "--", with: "-")
        }
        collapsed = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return collapsed.isEmpty ? "decision" : collapsed
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private func friendlyError(_ error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain,
           nsError.code == NSFileWriteNoPermissionError || nsError.code == NSFileReadNoPermissionError {
            return "File permission error: \(nsError.localizedDescription)"
        }
        return "File operation failed: \(nsError.localizedDescription)"
    }
}
