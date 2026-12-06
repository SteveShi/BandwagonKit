import SwiftUI
import BandwagonAPI
import BandwagonCore

public struct MigrationView: View {
    public let manager: VPSManager

    @State private var isLoadingLocations = false
    @State private var selectedLocation: BWGLocationItem?

    private var migrateAlertBinding: Binding<Bool> {
        Binding(
            get: { selectedLocation != nil },
            set: { if !$0 { selectedLocation = nil } }
        )
    }

    public init(manager: VPSManager) {
        self.manager = manager
    }

    public var body: some View {
        Form {
            if let current = manager.migrationLocations?.currentLocation {
                Section("Current Facility") {
                    LabeledContent(manager.migrationLocations?.descriptions?[current] ?? current) {
                        Text(current)
                            .font(.body.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Available Destinations") {
                if isLoadingLocations && manager.migrationLocations == nil {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Loading data center facilities…")
                            .foregroundStyle(.secondary)
                    }
                } else if let locations = manager.migrationLocations?.locationItems, !locations.isEmpty {
                    ForEach(locations) { item in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.body.weight(item.isCurrent ? .semibold : .regular))

                                Text(item.id)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if item.isCurrent {
                                Text("Current")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.green.opacity(0.12), in: Capsule())
                                    .foregroundStyle(.green)
                            } else {
                                Button("Migrate…") {
                                    selectedLocation = item
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(manager.isPerformingAction)
                            }
                        }
                    }
                } else {
                    ContentUnavailableView {
                        Label("No Migration Facilities", systemImage: "arrow.left.arrow.right")
                    } description: {
                        Text("No migration facilities are available for this plan.")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            }
        }
        .formStyle(.grouped)
        .task(id: manager.id) {
            selectedLocation = nil
            isLoadingLocations = true
            await manager.loadMigrationLocations()
            isLoadingLocations = false
        }
        .alert(
            "Migrate Server?",
            isPresented: migrateAlertBinding,
            presenting: selectedLocation
        ) { location in
            Button("Start Migration", role: .destructive) {
                Task { await manager.startMigration(to: location.id) }
                selectedLocation = nil
            }
            Button("Cancel", role: .cancel) {
                selectedLocation = nil
            }
        } message: { location in
            Text("Migrating to \(location.name) (\(location.id)) will temporarily stop the VPS and transfer disk data. Proceed?")
        }
    }
}
