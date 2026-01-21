import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: ChatViewModel
    let onClose: () -> Void

    var body: some View {
        ChatView(viewModel: viewModel, onClose: onClose)
            .sheet(isPresented: $viewModel.showDecisionSheet) {
                DecisionSheetView(viewModel: viewModel)
            }
            .frame(width: 420, height: 640)
    }
}

struct DecisionSheetView: View {
    @ObservedObject var viewModel: ChatViewModel
    @Environment(\.dismiss) private var dismiss

    private var isSaveDisabled: Bool {
        viewModel.decisionDraft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Log Decision")
                        .font(.system(size: 16, weight: .semibold))

                    formField(title: "Title", text: $viewModel.decisionDraft.title)
                    if isSaveDisabled {
                        Text("Title is required to save.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    textAreaField(title: "Context", text: $viewModel.decisionDraft.context)
                    textAreaField(title: "Options", text: $viewModel.decisionDraft.options)
                    textAreaField(title: "Decision", text: $viewModel.decisionDraft.decision)
                    textAreaField(title: "Why", text: $viewModel.decisionDraft.why)
                    textAreaField(title: "Tradeoffs", text: $viewModel.decisionDraft.tradeoffs)
                    textAreaField(title: "Follow-ups", text: $viewModel.decisionDraft.followUps)
                }
                .padding(20)
            }
            Divider()
            HStack {
                Button("Cancel") {
                    viewModel.cancelDecision()
                    dismiss()
                }
                Spacer()
                Button("Save") {
                    viewModel.saveDecision()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(isSaveDisabled)
            }
            .padding(16)
        }
        .frame(minWidth: 520, minHeight: 560)
    }

    private func formField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func textAreaField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
            TextEditor(text: text)
                .font(.system(size: 12))
                .frame(minHeight: 80, maxHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.black.opacity(0.15)))
        }
    }
}
