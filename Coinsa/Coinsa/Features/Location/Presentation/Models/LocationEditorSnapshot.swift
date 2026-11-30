//
//  LocationEditorSnapshot.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation

/// Снимок полей локации для сравнения изменений с обрезанным названием и округленным бюджетом.
struct LocationEditorSnapshot: Equatable {
    // MARK: - Свойства

    let name: String
    let startDate: Date
    let endDate: Date
    let locationCurrency: Currency
    let rateLocationToHome: Double
    let exchangeAdjustment: Double
    let budget: Double

    // MARK: - Инициализация

    /// Создает снимок локации с обрезанным названием и округленным бюджетом для сравнения изменений.
    /// - Parameters:
    ///   - name: Название до удаления крайних пробелов.
    ///   - startDate: Дата начала в формате хранения.
    ///   - endDate: Дата окончания в формате хранения.
    ///   - locationCurrency: Выбранная валюта локации.
    ///   - rateLocationToHome: Курс валюты локации к домашней валюте.
    ///   - exchangeAdjustment: Корректировка курса для новых трат.
    ///   - budget: Бюджет в домашней валюте до округления для сравнения.
    init(
        name: String,
        startDate: Date,
        endDate: Date,
        locationCurrency: Currency,
        rateLocationToHome: Double,
        exchangeAdjustment: Double,
        budget: Double
    ) {
        self.name = name.trimmed
        self.startDate = startDate
        self.endDate = endDate
        self.locationCurrency = locationCurrency
        self.rateLocationToHome = rateLocationToHome
        self.exchangeAdjustment = exchangeAdjustment
        self.budget = budget.rounded()
    }
}
