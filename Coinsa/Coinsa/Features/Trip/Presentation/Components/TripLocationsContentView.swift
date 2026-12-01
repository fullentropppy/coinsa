//
//  TripLocationsContentView.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import SwiftUI
import SwiftData

/// Группы локаций поездки с переходами к деталям и действиями родительского экрана.
struct TripLocationsContentView: View {
    // MARK: - Свойства

    let groups: [(status: EventStatus, locations: [Location])]
    let parentTripID: UUID
    let onCreate: () -> Void
    let onEdit: (Location) -> Void
    let onDelete: (Location) -> Void

    // MARK: - Тело View

    var body: some View {
        if groups.isEmpty {
            EmptyStateView(
                icon: Location.primaryIcon,
                title: .locationEmptyStateTitle,
                description: .locationEmptyStateDescription,
                buttonLabel: .locationAdd,
                action: onCreate
            )
            .listRowBackground(Color.clear)
        } else {
            ForEach(groups, id: \.status) { group in
                Section(group.status.safeLocalizedResourcePlural) {
                    ForEach(group.locations) { location in
                        NavigationLink { [location, parentTripID] in
                            LocationDetailView(location, parentTripID: parentTripID)
                        } label: {
                            LocationRowView(location)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            SwipeActions(
                                onDelete: { onDelete(location) },
                                onEdit: { onEdit(location) }
                            )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Превью

#Preview("With Locations") {
    @Previewable @State var preview = TripPreviewData(includeLocations: true, includeExpenses: true)

    NavigationStack {
        List {
            TripLocationsContentView(
                groups: TripDetailViewModel(trip: preview.trip).groupedLocations,
                parentTripID: preview.trip.id,
                onCreate: {},
                onEdit: { _ in },
                onDelete: { _ in }
            )
        }
    }
    .modelContainer(preview.container)
    .environment(preview.settingsStore)
}

#Preview("Without Locations") {
    @Previewable @State var preview = TripPreviewData()

    NavigationStack {
        List {
            TripLocationsContentView(
                groups: TripDetailViewModel(trip: preview.trip).groupedLocations,
                parentTripID: preview.trip.id,
                onCreate: {},
                onEdit: { _ in },
                onDelete: { _ in }
            )
        }
    }
    .modelContainer(preview.container)
    .environment(preview.settingsStore)
}
