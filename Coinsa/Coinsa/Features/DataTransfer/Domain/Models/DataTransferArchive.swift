//
//  DataTransferArchive.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 23.11.2026.
//

import Foundation

/// Версионируемый снимок данных со связями по UUID без служебных идентификаторов SwiftData и CloudKit.
/// Календарные компоненты записываются строками, а метаданные Date — без потери точности,
/// числом секунд относительно 01.01.2001 UTC через стандартное кодирование Foundation.
nonisolated struct DataTransferArchive: Codable, Equatable, Sendable {
    // MARK: - Свойства

    var format = "ru.dgritsenko.coinsa.archive"
    var schemaVersion = 1
    var exportedAt: Date
    var appVersion: String
    var appBuild: String
    var trips: [TripRecord]
    var locations: [LocationRecord]
    var expenses: [ExpenseRecord]
    var hasExportedAt = true

    private enum CodingKeys: String, CodingKey {
        case format, schemaVersion, exportedAt, appVersion, appBuild, trips, locations, expenses
    }

    // MARK: - Записи снимка

    /// Сохраненные поля поездки без обратного списка дочерних локаций.
    struct TripRecord: Codable, Equatable, Identifiable, Sendable {
        var id: UUID
        var name: String
        var startDate: String
        var endDate: String
        var homeCurrencyCode: String
        var generalExpensesBudget: Double = 0
        var createdAt: Date
        var updatedAt: Date
        var hasUpdatedAt = true

        private enum CodingKeys: String, CodingKey {
            case id, name, startDate, endDate, homeCurrencyCode, generalExpensesBudget, createdAt, updatedAt
        }
    }

    /// Сохраненные поля локации со ссылкой на родительскую поездку по UUID.
    struct LocationRecord: Codable, Equatable, Identifiable, Sendable {
        var id: UUID
        var tripID: UUID
        var name: String
        var startDate: String
        var endDate: String
        var locationCurrencyCode: String
        var rateLocationToHome: Double
        var exchangeAdjustment: Double
        var budget: Double
        var createdAt: Date
        var updatedAt: Date
        var hasUpdatedAt = true

        private enum CodingKeys: String, CodingKey {
            case id, tripID, name, startDate, endDate, locationCurrencyCode
            case rateLocationToHome, exchangeAdjustment, budget, createdAt, updatedAt
        }
    }

    /// Полный снимок траты с независимыми гражданскими компонентами и метаданными момента.
    struct ExpenseRecord: Codable, Equatable, Identifiable, Sendable {
        var id: UUID
        @RequiredNullable var locationID: UUID?
        @RequiredNullable var tripID: UUID? = nil
        var civilDateTime: String
        @RequiredNullable var actualDate: Date?
        @RequiredNullable var timeZoneID: String?
        var homeAmount: Double
        var expenseCurrencyCode: String
        var rateExpenseToHome: Double
        var rateExpenseToLocation: Double
        var paymentMethodRaw: String
        var exchangeAdjustment: Double
        var categoryRaw: String
        var subcategoryRaw: String
        @RequiredNullable var latitude: Double?
        @RequiredNullable var longitude: Double?
        @RequiredNullable var horizontalAccuracy: Double?
        @RequiredNullable var comment: String?
        var isExcludedFromDailySpending = false
        var createdAt: Date
        var updatedAt: Date
        var hasUpdatedAt = true
        var hasActualDate = true
        var hasTimeZoneID = true

        private enum CodingKeys: String, CodingKey {
            case id, locationID, tripID, civilDateTime, actualDate, timeZoneID, homeAmount, expenseCurrencyCode
            case rateExpenseToHome, rateExpenseToLocation, paymentMethodRaw, exchangeAdjustment
            case categoryRaw, subcategoryRaw, latitude, longitude, horizontalAccuracy, comment
            case isExcludedFromDailySpending, createdAt, updatedAt
        }
    }
}

extension DataTransferArchive {
    /// Читает единый формат, дополняя отсутствующие служебные поля и пустые списки.
    /// - Parameter decoder: Декодер файла; одна опорная дата используется для всех новых метаданных.
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        format = try container.decode(String.self, forKey: .format)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        let exportedAt = try container.decodeIfPresent(Date.self, forKey: .exportedAt)
        self.exportedAt = exportedAt ?? decoder.dataTransferImportDate
        hasExportedAt = exportedAt != nil
        appVersion = try container.decodeIfPresent(String.self, forKey: .appVersion) ?? ""
        appBuild = try container.decodeIfPresent(String.self, forKey: .appBuild) ?? ""
        guard container.contains(.trips) || container.contains(.locations) || container.contains(.expenses) else {
            throw DataTransferError.invalidFile
        }
        trips = try container.decodeIfPresent([TripRecord].self, forKey: .trips) ?? []
        locations = try container.decodeIfPresent([LocationRecord].self, forKey: .locations) ?? []
        expenses = try container.decodeIfPresent([ExpenseRecord].self, forKey: .expenses) ?? []
    }
}

extension DataTransferArchive.TripRecord {
    /// Читает поездку, назначая отсутствующие UUID и служебные даты до предварительного просмотра.
    /// - Parameter decoder: Декодер записи единственного поддерживаемого формата.
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        startDate = try container.decode(String.self, forKey: .startDate)
        endDate = try container.decode(String.self, forKey: .endDate)
        homeCurrencyCode = try container.decode(String.self, forKey: .homeCurrencyCode)
        generalExpensesBudget = try container.decodeIfPresent(Double.self, forKey: .generalExpensesBudget) ?? 0
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? decoder.dataTransferImportDate
        let updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        self.updatedAt = updatedAt ?? decoder.dataTransferImportDate
        hasUpdatedAt = updatedAt != nil
    }
}

extension DataTransferArchive.LocationRecord {
    /// Читает локацию с обязательным UUID поездки и необязательными служебными метаданными.
    /// - Parameter decoder: Декодер записи; поездка может находиться в файле или локальной базе.
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        tripID = try container.decode(UUID.self, forKey: .tripID)
        name = try container.decode(String.self, forKey: .name)
        startDate = try container.decode(String.self, forKey: .startDate)
        endDate = try container.decode(String.self, forKey: .endDate)
        locationCurrencyCode = try container.decode(String.self, forKey: .locationCurrencyCode)
        rateLocationToHome = try container.decode(Double.self, forKey: .rateLocationToHome)
        exchangeAdjustment = try container.decodeIfPresent(Double.self, forKey: .exchangeAdjustment) ?? 0
        budget = try container.decodeIfPresent(Double.self, forKey: .budget) ?? 0
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? decoder.dataTransferImportDate
        let updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        self.updatedAt = updatedAt ?? decoder.dataTransferImportDate
        hasUpdatedAt = updatedAt != nil
    }
}

extension DataTransferArchive.ExpenseRecord {
    /// Читает трату с обязательным единственным владельцем, не выдумывая фактический момент и пояс.
    /// - Parameter decoder: Декодер записи; пропущенные необязательные поля равнозначны отсутствующим данным.
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let locationID = try container.decodeIfPresent(UUID.self, forKey: .locationID)
        let tripID = try container.decodeIfPresent(UUID.self, forKey: .tripID)
        _locationID = RequiredNullable(wrappedValue: locationID)
        _tripID = RequiredNullable(wrappedValue: tripID)
        guard (locationID != nil) != (tripID != nil) else { throw DataTransferError.invalidRelationships }
        civilDateTime = try container.decode(String.self, forKey: .civilDateTime)
        _actualDate = RequiredNullable(wrappedValue: try container.decodeIfPresent(Date.self, forKey: .actualDate))
        _timeZoneID = RequiredNullable(wrappedValue: try container.decodeIfPresent(String.self, forKey: .timeZoneID))
        hasActualDate = container.contains(.actualDate)
        hasTimeZoneID = container.contains(.timeZoneID)
        homeAmount = try container.decode(Double.self, forKey: .homeAmount)
        expenseCurrencyCode = try container.decode(String.self, forKey: .expenseCurrencyCode)
        rateExpenseToHome = try container.decode(Double.self, forKey: .rateExpenseToHome)
        if let rate = try container.decodeIfPresent(Double.self, forKey: .rateExpenseToLocation) {
            rateExpenseToLocation = rate
        } else if tripID != nil {
            rateExpenseToLocation = rateExpenseToHome
        } else {
            throw DataTransferError.invalidValues
        }
        paymentMethodRaw = try container.decode(String.self, forKey: .paymentMethodRaw)
        exchangeAdjustment = try container.decodeIfPresent(Double.self, forKey: .exchangeAdjustment) ?? 0
        categoryRaw = try container.decode(String.self, forKey: .categoryRaw)
        subcategoryRaw = try container.decode(String.self, forKey: .subcategoryRaw)
        _latitude = RequiredNullable(wrappedValue: try container.decodeIfPresent(Double.self, forKey: .latitude))
        _longitude = RequiredNullable(wrappedValue: try container.decodeIfPresent(Double.self, forKey: .longitude))
        _horizontalAccuracy = RequiredNullable(wrappedValue: try container.decodeIfPresent(Double.self, forKey: .horizontalAccuracy))
        _comment = RequiredNullable(wrappedValue: try container.decodeIfPresent(String.self, forKey: .comment))
        isExcludedFromDailySpending = try container.decodeIfPresent(Bool.self, forKey: .isExcludedFromDailySpending) ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? decoder.dataTransferImportDate
        let updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        self.updatedAt = updatedAt ?? decoder.dataTransferImportDate
        hasUpdatedAt = updatedAt != nil
    }
}

private extension Decoder {
    nonisolated var dataTransferImportDate: Date {
        userInfo[.dataTransferImportDate] as? Date ?? Date()
    }
}
