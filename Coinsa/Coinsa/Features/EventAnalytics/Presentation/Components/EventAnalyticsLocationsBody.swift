//
//  EventAnalyticsLocationsBody.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 15.11.2026.
//

import Charts
import SwiftData
import SwiftUI

/// Диаграмма долей трат и список локаций поездки.
struct EventAnalyticsLocationsBody: View {
    // MARK: - Состояние

    @State private var isChartVisible = false

    // MARK: - Хранимые свойства

    private let viewModel: EventAnalyticsViewModel

    // MARK: - Инициализация

    /// Создает содержимое вкладки локаций для аналитики поездки.
    /// - Parameter viewModel: Локации и их суммы в домашней валюте поездки.
    init(viewModel: EventAnalyticsViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - Тело View

    var body: some View {
        let locationSlices = viewModel.locationSlices
        let slices = viewModel.displayedLocationSlices(from: locationSlices)

        if slices.isEmpty {
            EmptyStateView(icon: AppSymbols.chartXyaxisLine, title: .analyticsEmptyStateTitle)
                .listRowBackground(Color.clear)
        } else {
            if slices.count > 1 && slices.contains(where: { $0.homeAmount > 0 }) {
                locationsChartSection(slices: slices, colorOrder: locationSlices)
            }
            locationsListSection(slices: slices, colorOrder: locationSlices)
        }
    }

    // MARK: - Секции

    /// Строит диаграмму положительных сумм с устойчивыми цветами независимо от порядка отображения локаций.
    /// - Parameters:
    ///   - slices: Суммы локаций для отображения на диаграмме.
    ///   - colorOrder: Базовый порядок локаций для назначения постоянных цветов.
    private func locationsChartSection(slices: [EventLocationAnalyticsSlice], colorOrder: [EventLocationAnalyticsSlice]) -> some View {
        Section {
            Chart(slices.filter { $0.homeAmount > 0 }) { slice in
                SectorMark(
                    angle: .value("", slice.homeAmount),
                    innerRadius: .fixed(ViewLayout.AnalyticsDonutChart.innerRadius),
                    angularInset: ViewLayout.AnalyticsDonutChart.angularInset
                )
                .cornerRadius(ViewLayout.AnalyticsDonutChart.sectorCornerRadius)
                .foregroundStyle(color(for: slice, in: colorOrder).gradient)
            }
            .frame(height: ViewLayout.AnalyticsDonutChart.height)
            .opacity(isChartVisible ? 1 : 0)
            .animation(.snappy, value: isChartVisible)
            .onAppear {
                isChartVisible = true
            }
        }
        .listRowBackground(Color.clear)
    }

    /// Создает переходы к аналитике локаций с захватом только модели назначения в построителе экрана.
    /// - Parameters:
    ///   - slices: Локации в порядке отображения списка.
    ///   - colorOrder: Базовый порядок локаций для согласования цветов с диаграммой.
    private func locationsListSection(slices: [EventLocationAnalyticsSlice], colorOrder: [EventLocationAnalyticsSlice]) -> some View {
        Section {
            ForEach(slices) { slice in
                NavigationLink { [location = slice.location] in
                    AnalyticsDestinationView { [location] in
                        EventAnalyticsView(
                            data: LocationDetailViewModel(location: location).eventAnalyticsData,
                            navigationTitle: .analyticsNavigationTitleLocation,
                            screenContextSubtitle: location.screenContextSubtitle
                        )
                    }
                } label: {
                    locationRow(for: slice, slices: slices, colorOrder: colorOrder)
                }
            }
        }
    }

    // MARK: - Компоненты

    /// Показывает сумму и количество трат локации, добавляя долю и устойчивый цвет при сравнении нескольких локаций.
    /// - Parameters:
    ///   - slice: Данные отображаемой локации.
    ///   - slices: Локации, относительно которых рассчитывается доля.
    ///   - colorOrder: Базовый порядок локаций для назначения цвета.
    private func locationRow(for slice: EventLocationAnalyticsSlice, slices: [EventLocationAnalyticsSlice], colorOrder: [EventLocationAnalyticsSlice]) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: ViewLayout.Row.contentSpacing) {
                Text(slice.location.name)
                HStack(spacing: ViewLayout.Row.metadataSpacing) {
                    if slices.count > 1 {
                        DotView(color(for: slice, in: colorOrder))
                        Text(viewModel.shareValue(for: slice, among: slices).percentFormat())
                            .appTextStyle(.secondaryNumber)
                        DotDivider.secondarySmall()
                    }
                    CountLabel.secondarySmall(slice.expenseCount, icon: Expense.primaryIcon)
                }
            }
            Spacer()
            AmountStack(
                homeAmount: slice.homeAmount,
                homeCurrency: viewModel.homeCurrency
            )
        }
    }

    // MARK: - Вспомогательные методы

    private func color(for slice: EventLocationAnalyticsSlice, in slices: [EventLocationAnalyticsSlice]) -> Color {
        let index = slices.firstIndex { $0.id == slice.id } ?? 0
        return ChartPalette.color(at: index, id: slice.id)
    }
}

// MARK: - Превью

#Preview("With Expenses") {
    @Previewable @State var preview = ExpenseMapPreviewData(forTrip: true)

    NavigationStack {
        List {
            EventAnalyticsLocationsBody(viewModel: EventAnalyticsViewModel(data: preview.analyticsData))
        }
    }
    .modelContainer(preview.container)
    .environment(preview.settingsStore)
}

#Preview("Without Expenses") {
    @Previewable @State var preview = ExpenseMapPreviewData(forTrip: true, includeExpenses: false)

    NavigationStack {
        List {
            EventAnalyticsLocationsBody(viewModel: EventAnalyticsViewModel(data: preview.analyticsData))
        }
    }
    .modelContainer(preview.container)
    .environment(preview.settingsStore)
}

#Preview("Without Locations") {
    @Previewable @State var preview = TripPreviewData(includeExpenses: true)

    NavigationStack {
        List {
            EventAnalyticsLocationsBody(
                viewModel: EventAnalyticsViewModel(data: TripDetailViewModel(trip: preview.trip).eventAnalyticsData)
            )
        }
    }
    .modelContainer(preview.container)
    .environment(preview.settingsStore)
}
