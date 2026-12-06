import SwiftUI
import BandwagonAPI
import BandwagonCore

public struct SnapshotsView: View {
    public let manager: VPSManager

    @State private var isLoadingSnapshots = false
    @State private var showCreateSheet = false
    @State private var snapshotDescription = ""
    @State private var snapshotToRestore: BWGSnapshotItem?
    @State private var snapshotToDelete: BWGSnapshotItem?

    private var restoreAlertBinding: Binding<Bool> {
        Binding(
            get: { snapshotToRestore != nil },
            set: { if !$0 { snapshotToRestore = nil } }
        )
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { snapshotToDelete != nil },
            set: { if !$0 { snapshotToDelete = nil } }
        )
    }

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(manager.snapshots.count) snapshots")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                Spacer()

                if !manager.snapshots.isEmpty {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Label("Create Snapshot…", systemImage: "camera")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(manager.isPerformingAction)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Divider()

            if isLoadingSnapshots && manager.snapshots.isEmpty {
                ProgressView("Loading snapshots…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.snapshots.isEmpty {
                ContentUnavailableView {
                    Label("No Snapshots", systemImage: "camera")
                } description: {
                    Text("Create a snapshot to back up your server disk state.")
                } actions: {
                    Button("Create Snapshot…") {
                        showCreateSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(manager.snapshots) {
                    TableColumn("Snapshot") { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.fileName)
                                .font(.body.monospaced())
                                .textSelection(.enabled)

                            if let desc = item.description, !desc.isEmpty {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    TableColumn("OS") { item in
                        Text(item.os ?? "—")
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 110, ideal: 150)

                    TableColumn("Size") { item in
                        if let size = item.size {
                            Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        } else {
                            Text("—")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .width(min: 80, ideal: 100)

                    TableColumn("Actions") { item in
                        HStack(spacing: 8) {
                            Button("Restore…") {
                                snapshotToRestore = item
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(manager.isPerformingAction)

                            Button(role: .destructive) {
                                snapshotToDelete = item
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(manager.isPerformingAction)
                            .help("Delete Snapshot")
                        }
                    }
                    .width(min: 130, ideal: 145)
                }
            }
        }
        .task(id: manager.id) {
            snapshotToRestore = nil
            snapshotToDelete = nil
            isLoadingSnapshots = true
            await manager.loadSnapshots()
            isLoadingSnapshots = false
        }
        .sheet(isPresented: $showCreateSheet, onDismiss: {
            snapshotDescription = ""
        }) {
            CreateSnapshotSheet(
                descriptionText: $snapshotDescription,
                onCreate: { desc in
                    Task { await manager.createSnapshot(description: desc) }
                }
            )
        }
        .alert(
            "Restore Snapshot?",
            isPresented: restoreAlertBinding,
            presenting: snapshotToRestore
        ) { item in
            Button("Restore", role: .destructive) {
                Task { await manager.restoreSnapshot(key: item.fileName) }
                snapshotToRestore = nil
            }
            Button("Cancel", role: .cancel) {
                snapshotToRestore = nil
            }
        } message: { item in
            Text("Restoring \"\(item.fileName)\" will overwrite the current VPS disk. Proceed?")
        }
        .alert(
            "Delete Snapshot?",
            isPresented: deleteAlertBinding,
            presenting: snapshotToDelete
        ) { item in
            Button("Delete", role: .destructive) {
                Task { await manager.deleteSnapshot(key: item.fileName) }
                snapshotToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                snapshotToDelete = nil
            }
        } message: { item in
            Text("Delete snapshot \"\(item.fileName)\"? This action cannot be undone.")
        }
    }
}

private struct CreateSnapshotSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var descriptionText: String
    let onCreate: (String?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Create Snapshot") {
                    TextField("Description", text: $descriptionText, prompt: Text("Optional"))
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Create") {
                    let trimmed = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
                    dismiss()
                    onCreate(trimmed.isEmpty ? nil : trimmed)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 400, height: 180)
    }
}
