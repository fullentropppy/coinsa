//
//  ExpenseEditorSnapshot.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation

/// Снимок полей траты для сравнения изменений без дополнительного округления сумм и курсов.
struct ExpenseEditorSnapshot: Equatable {
    // MARK: - Свойства
    
    let date: Date
    let homeAmount: Double
    let expenseCurrency: Currency
    let rateExpenseToHome: Double
    let rateExpenseToLocation: Double
    let paymentMethod: PaymentMethod
    let exchangeAdjustment: Double
    let category: ExpenseCategory
    let subcategory: ExpenseSubcategory
    let coordinate: Coordinate?
    let comment: String?
    let isExcludedFromDailySpending: Bool
    
    // MARK: - Инициализация
    
    /// Создает снимок полей траты для сравнения с исходным состоянием редактора.
    /// - Parameters:
    ///   - date: Гражданские дата и время траты.
    ///   - homeAmount: Сумма в домашней валюте.
    ///   - expenseCurrency: Валюта траты.
    ///   - rateExpenseToHome: Сохраняемый курс к домашней валюте.
    ///   - rateExpenseToLocation: Сохраняемый курс к валюте локации.
    ///   - paymentMethod: Способ оплаты.
    ///   - exchangeAdjustment: Корректировка курса.
    ///   - category: Категория траты.
    ///   - subcategory: Подкатегория траты.
    ///   - coordinate: Место траты.
    ///   - comment: Комментарий.
    ///   - isExcludedFromDailySpending: Исключение из дневных трат.
    init(
        date: Date,
        homeAmount: Double,
        expenseCurrency: Currency,
        rateExpenseToHome: Double,
        rateExpenseToLocation: Double,
        paymentMethod: PaymentMethod,
        exchangeAdjustment: Double,
        category: ExpenseCategory,
        subcategory: ExpenseSubcategory,
        coordinate: Coordinate?,
        comment: String?,
        isExcludedFromDailySpending: Bool
    ) {
        self.date = date
        self.homeAmount = homeAmount
        self.expenseCurrency = expenseCurrency
        self.rateExpenseToHome = rateExpenseToHome
        self.rateExpenseToLocation = rateExpenseToLocation
        self.paymentMethod = paymentMethod
        self.exchangeAdjustment = exchangeAdjustment
        self.category = category
        self.subcategory = subcategory
        self.coordinate = coordinate
        self.comment = comment
        self.isExcludedFromDailySpending = isExcludedFromDailySpending
    }
}
