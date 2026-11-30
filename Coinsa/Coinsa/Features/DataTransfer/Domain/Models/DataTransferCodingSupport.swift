//
//  DataTransferCodingSupport.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation

extension CodingUserInfoKey {
    nonisolated static let dataTransferImportDate = CodingUserInfoKey(rawValue: "dataTransferImportDate")!
}

/// Сохраняет явный JSON null для необязательных полей полного экспорта.
@propertyWrapper
nonisolated struct RequiredNullable<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    // MARK: - Свойства

    var wrappedValue: Value?

    // MARK: - Инициализация

    /// Сохраняет необязательное значение, ключ которого всегда записывается при полном экспорте.
    /// - Parameter wrappedValue: Значение или явное отсутствие значения.
    init(wrappedValue: Value?) {
        self.wrappedValue = wrappedValue
    }

    /// Декодирует присутствующий ключ, допускающий JSON null.
    /// - Parameter decoder: Декодер значения обязательного ключа.
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        wrappedValue = container.decodeNil() ? nil : try container.decode(Value.self)
    }

    // MARK: - Кодирование

    /// Записывает обязательный ключ, используя явный JSON null при отсутствии значения.
    /// - Parameter encoder: Кодер значения обязательного ключа.
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let wrappedValue {
            try container.encode(wrappedValue)
        } else {
            try container.encodeNil()
        }
    }
}

/// Причины отказа до изменения постоянных данных.
nonisolated enum DataTransferError: Error, Equatable {
    // MARK: - Значения

    case invalidFile
    case unsupportedVersion
    case duplicateID
    case invalidRelationships
    case invalidValues
    case currencyConflict
    case changedSincePreview
    case localChanges
    case fileTooLarge
}

