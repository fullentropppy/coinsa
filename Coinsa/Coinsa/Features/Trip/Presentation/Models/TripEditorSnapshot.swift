//
//  TripEditorSnapshot.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation

/// Снимок полей поездки для сравнения изменений с удалением крайних пробелов из названия.
struct TripEditorSnapshot: Equatable {
    // MARK: - Свойства

    let name: String
    let startDate: Date
    let endDate: Date
    let homeCurrency: Currency
    let generalExpensesBudget: Double

    // MARK: - Инициализация

    /// Создает снимок поездки, удаляя крайние пробелы из названия.
    /// - Parameters:
    ///   - name: Название поездки.
    ///   - startDate: Начальная гражданская дата.
    ///   - endDate: Конечная гражданская дата.
    ///   - homeCurrency: Домашняя валюта.
    ///   - generalExpensesBudget: Бюджет общих трат.
    init(name: String, startDate: Date, endDate: Date, homeCurrency: Currency, generalExpensesBudget: Double) {
        self.name = name.trimmed
        self.startDate = startDate
        self.endDate = endDate
        self.homeCurrency = homeCurrency
        self.generalExpensesBudget = generalExpensesBudget
    }
}
