//
//  FullScreenMapView.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 23.08.2026.
//

import MapKit
import SwiftUI

/// Полноэкранная карта для просмотра или выбора географической координаты.
struct FullScreenMapView: View {
    // MARK: - Окружение

    @Environment(AppSettingsStore.self) private var settingsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.haptics) private var haptics

    // MARK: - Состояние

    @Binding private var coordinate: Coordinate?
    @State private var draftCoordinate: Coordinate?
    @State private var cameraPosition: MapCameraPosition
    @State private var currentLocationProvider = CurrentLocationProvider()
    @State private var isGeolocating = false
    @State private var locationTask: Task<Void, Never>?
    @State private var isShowingGeolocationError = false

    // MARK: - Свойства

    private let title: LocalizedStringResource
    private let markerTitle: LocalizedStringResource
    private let markerSystemImage: String?
    private let markerTint: Color?
    private let isEditable: Bool
    private let errorTitle: LocalizedStringResource?
    private let errorMessage: LocalizedStringResource?

    // MARK: - Инициализация

    /// Создает полноэкранную карту для редактирования координаты.
    /// - Parameters:
    ///   - coordinate: Привязка к объекту координат.
    ///   - title: Заголовок навигационной панели.
    ///   - markerTitle: Заголовок маркера на карте.
    ///   - markerSystemImage: Имя SF Symbol для маркера; `nil` сохраняет стандартную иконку.
    ///   - markerTint: Цвет заливки маркера; `nil` сохраняет системный цвет.
    ///   - errorTitle: Заголовок предупреждения об ошибке геолокации.
    ///   - errorMessage: Сообщение предупреждения об ошибке геолокации.
    init(
        coordinate: Binding<Coordinate?>,
        title: LocalizedStringResource,
        markerTitle: LocalizedStringResource,
        markerSystemImage: String? = nil,
        markerTint: Color? = nil,
        errorTitle: LocalizedStringResource,
        errorMessage: LocalizedStringResource
    ) {
        let initialCoordinate = coordinate.wrappedValue

        _coordinate = coordinate
        _draftCoordinate = State(initialValue: initialCoordinate)
        _cameraPosition = State(initialValue: Self.cameraPosition(for: initialCoordinate))
        self.title = title
        self.markerTitle = markerTitle
        self.markerSystemImage = markerSystemImage
        self.markerTint = markerTint
        self.errorTitle = errorTitle
        self.errorMessage = errorMessage
        self.isEditable = true
    }

    /// Создает полноэкранную карту только для чтения.
    /// - Parameters:
    ///   - coordinate: Объект координат для отображения.
    ///   - title: Заголовок навигационной панели.
    ///   - markerTitle: Заголовок маркера на карте.
    ///   - markerSystemImage: Имя SF Symbol для маркера; `nil` сохраняет стандартную иконку.
    ///   - markerTint: Цвет заливки маркера; `nil` сохраняет системный цвет.
    init(
        coordinate: Coordinate,
        title: LocalizedStringResource,
        markerTitle: LocalizedStringResource,
        markerSystemImage: String? = nil,
        markerTint: Color? = nil
    ) {
        _coordinate = .constant(coordinate)
        _draftCoordinate = State(initialValue: coordinate)
        _cameraPosition = State(initialValue: Self.cameraPosition(for: coordinate))
        self.title = title
        self.markerTitle = markerTitle
        self.markerSystemImage = markerSystemImage
        self.markerTint = markerTint
        self.errorTitle = nil
        self.errorMessage = nil
        self.isEditable = false
    }

    // MARK: - Тело View

    var body: some View {
        NavigationStack {
            mapContent
                .navigationTitle(title)
                .navigationSubtitle(draftCoordinate?.formattedDescription ?? "")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    toolbarContent
                }
                .notificationAlert(
                    isPresented: $isShowingGeolocationError,
                    title: errorTitle ?? .errorUnknownTitle,
                    message: errorMessage ?? .errorUnknownMessage,
                    isError: true
                )
                .onDisappear {
                    locationTask?.cancel()
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    mapBottomBar
                }
        }
    }

    // MARK: - Компоненты

    private var mapContent: some View {
        Map(position: $cameraPosition, interactionModes: .all) {
            if let draftCoordinate {
                if let markerTint {
                    markerContent(for: draftCoordinate).tint(markerTint)
                } else {
                    markerContent(for: draftCoordinate)
                }
            }
        }
        .safeAreaPadding(MapLayout.controlsInset)
        .onMapCameraChange(frequency: .continuous) { context in
            if isEditable, cameraPosition.positionedByUser || draftCoordinate == nil {
                draftCoordinate = Coordinate(context.camera.centerCoordinate, horizontalAccuracy: nil)
            }
        }
    }

    @MapContentBuilder
    private func markerContent(for coordinate: Coordinate) -> some MapContent {
        if let markerSystemImage {
            Marker(String(localized: markerTitle), systemImage: markerSystemImage, coordinate: coordinate.coreLocationCoordinate)
        } else {
            Marker(String(localized: markerTitle), coordinate: coordinate.coreLocationCoordinate)
        }
    }

    private var mapBottomBar: some View {
        HStack {
            if !settingsStore.isFloatingButtonOnLeft {
                Spacer()
            }

            if isEditable {
                Button {
                    guard locationTask == nil else { return }
                    haptics.trigger(.tap)
                    locationTask = Task {
                        await determineCurrentLocation()
                        locationTask = nil
                    }
                } label: {
                    if isGeolocating {
                        ProgressView()
                    } else {
                        Image(systemName: AppSymbols.locationFill)
                    }
                }
                .disabled(isGeolocating)
                .padding(MapLayout.buttonPadding)
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: .circle)
            } else {
                Button {
                    centerOnSelectedLocation()
                } label: {
                    Image(systemName: AppSymbols.scope)
                }
                .disabled(draftCoordinate == nil)
                .padding(MapLayout.buttonPadding)
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: .circle)
            }
            
            if settingsStore.isFloatingButtonOnLeft {
                Spacer()
            }
        }
        .padding(.horizontal, MapLayout.bottomBarInset)
        .padding(.bottom, MapLayout.bottomBarInset)
    }
    
    // MARK: - Тулбар
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            ToolbarButton.close {
                dismiss()
            }
        }
        
        if isEditable {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ToolbarButton.ok {
                    if isEditable {
                        haptics.trigger(.tap)
                    }
                    coordinate = draftCoordinate
                    dismiss()
                }
            }
        }
    }

    // MARK: - Действия

    /// Определяет геопозицию и перемещает черновик метки с камерой; отмена не показывает ошибку пользователю.
    private func determineCurrentLocation() async {
        guard !isGeolocating else { return }
        isGeolocating = true
        defer { isGeolocating = false }

        do {
            let location = try await currentLocationProvider.requestCurrentLocation()
            try Task.checkCancellation()
            let currentCoordinate = Coordinate(location)
            withAnimation {
                draftCoordinate = currentCoordinate
                cameraPosition = Self.cameraPosition(for: currentCoordinate)
            }
        } catch is CancellationError {
            return
        } catch {
            isShowingGeolocationError = true
        }
    }

    private func centerOnSelectedLocation() {
        withAnimation {
            cameraPosition = Self.cameraPosition(for: draftCoordinate)
        }
    }

    // MARK: - Инфраструктура

    private static func cameraPosition(for coordinate: Coordinate?) -> MapCameraPosition {
        guard let coordinate else {
            return .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                    span: MKCoordinateSpan(latitudeDelta: MapLayout.overviewSpanDelta, longitudeDelta: MapLayout.overviewSpanDelta)
                )
            )
        }

        return .region(
            MKCoordinateRegion(
                center: coordinate.coreLocationCoordinate,
                span: MKCoordinateSpan(latitudeDelta: MapLayout.detailSpanDelta, longitudeDelta: MapLayout.detailSpanDelta)
            )
        )
    }
}

// MARK: - Превью

#Preview("Reading") {
    @Previewable @State var settingsStore = PreviewEnvironment.makeSettingsStore()

    let coordinate = PreviewGenerator.makeExampleCoordinate()
    FullScreenMapView(
        coordinate: coordinate,
        title: .expenseSubcategoryBreakfast,
        markerTitle: .expensePlace
    )
    .environment(settingsStore)
}

#Preview("Editing") {
    @Previewable @State var settingsStore = PreviewEnvironment.makeSettingsStore()

    @Previewable @State var coordinate: Coordinate? = PreviewGenerator.makeExampleCoordinate()
    FullScreenMapView(
        coordinate: $coordinate,
        title: .expenseSubcategoryBreakfast,
        markerTitle: .expensePlace,
        markerSystemImage: ExpenseSubcategory.breakfast.secondaryIcon,
        markerTint: ExpenseSubcategory.breakfast.accentColor,
        errorTitle: .expensePlaceErrorTitle,
        errorMessage: .expensePlaceErrorMessage
    )
    .environment(settingsStore)
}
