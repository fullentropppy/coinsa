//
//  DataTransferCodec.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation

/// Кодирование снимков без округления чисел и метаданных времени.
nonisolated enum DataTransferCodec {
    // MARK: - Константы

    static let maximumFileSize = 20 * 1_024 * 1_024
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    // MARK: - Кодирование и чтение

    /// Проверяет и кодирует снимок, сохраняя исходную точность чисел и ограничение размера файла.
    /// - Parameter archive: Полный снимок связанных записей.
    /// - Returns: JSON-содержимое файла Coinsa.
    static func encode(_ archive: DataTransferArchive) throws -> Data {
        try DataTransferValidation.validate(archive)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(archive)
        guard data.count <= maximumFileSize else { throw DataTransferError.fileTooLarge }
        return data
    }

    /// Читает версию и обязательные поля; целостность связей проверяется с локальными родителями в плане импорта.
    /// - Parameter data: Содержимое файла с ограниченным размером.
    /// - Returns: Записи с назначенными UUID и метаданными; суммы и гражданские даты не пересчитываются.
    static func decode(_ data: Data) throws -> DataTransferArchive {
        guard data.count <= maximumFileSize else { throw DataTransferError.fileTooLarge }
        let archive: DataTransferArchive
        do {
            let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard header?["format"] as? String == "ru.dgritsenko.coinsa.archive" else {
                throw DataTransferError.invalidFile
            }
            guard header?["schemaVersion"] as? Int == 1 else {
                throw DataTransferError.unsupportedVersion
            }
            let decoder = JSONDecoder()
            decoder.userInfo[.dataTransferImportDate] = Date()
            archive = try decoder.decode(DataTransferArchive.self, from: data)
        } catch let error as DataTransferError {
            throw error
        } catch {
            throw DataTransferError.invalidFile
        }
        return archive
    }

    // MARK: - Формат хранения дат

    /// Записывает календарные компоненты в стабильном формате без зависимости от пояса устройства.
    /// - Parameters:
    ///   - date: Дата в UTC-представлении календарных компонентов.
    ///   - includesTime: Добавлять гражданское время с точностью до секунд.
    /// - Returns: День или дата и время; пустая строка для значений вне диапазона годов 0001–9999.
    static func dateString(_ date: Date, includesTime: Bool = false) -> String {
        let seconds = date.timeIntervalSinceReferenceDate
        guard seconds.isFinite, (-63_113_904_000..<252_423_993_600).contains(seconds) else { return "" }
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        if includesTime {
            return day + String(format: "T%02d:%02d:%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
        }
        return day
    }

    /// Читает календарные компоненты, отклоняя несуществующие даты и отклонения от формата.
    /// - Parameters:
    ///   - string: День или гражданские дата и время из файла.
    ///   - includesTime: Ожидать время с точностью до секунд.
    /// - Returns: UTC-представление компонентов без вычисления фактического момента траты.
    static func date(_ string: String, includesTime: Bool = false) throws -> Date {
        let bytes = Array(string.utf8)
        guard bytes.count == (includesTime ? 19 : 10), bytes[4] == 45, bytes[7] == 45 else {
            throw DataTransferError.invalidValues
        }
        if includesTime {
            guard bytes[10] == 84, bytes[13] == 58, bytes[16] == 58 else { throw DataTransferError.invalidValues }
        }
        let digitPositions = includesTime ? [0..<4, 5..<7, 8..<10, 11..<13, 14..<16, 17..<19] : [0..<4, 5..<7, 8..<10]
        guard digitPositions.allSatisfy({ range in bytes[range].allSatisfy { (48...57).contains($0) } }) else {
            throw DataTransferError.invalidValues
        }
        let values = digitPositions.map { range in bytes[range].reduce(0) { $0 * 10 + Int($1 - 48) } }
        var components = DateComponents(year: values[0], month: values[1], day: values[2])
        if includesTime {
            components.hour = values[3]
            components.minute = values[4]
            components.second = values[5]
        }
        guard let date = calendar.date(from: components), dateString(date, includesTime: includesTime) == string else {
            throw DataTransferError.invalidValues
        }
        return date
    }
}
