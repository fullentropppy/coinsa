//
//  ExpenseEditorDraft.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 30.11.2026.
//

import Foundation
import SwiftData

/// Начальные значения редактора для создания, изменения, копирования и переноса траты.
@MainActor
struct ExpenseEditorDraft {
    // MARK: - Свойства

    let location: Location?
    let trip: Trip?
    let expense: Expense?
    let date: Date
    let homeAmount: Double
    let expenseAmount: Double
    let expenseCurrency: Currency
    let rateExpenseToHome: Double
    let rateExpenseToLocation: Double
    let paymentMethod: PaymentMethod
    let exchangeAdjustment: Double
    let category: ExpenseCategory
    let subcategory: ExpenseSubcategory
    let coordinate: Coordinate?
    let comment: String
    let isExcludedFromDailySpending: Bool

    private(set) var copiedDateMetadata: ExpenseCopyDateMetadata?
    private(set) var moveContext: ExpenseMoveContext?
    private(set) var needsDestinationLocationRate = false

    // MARK: - Инициализация
    
    /// Подготавливает начальные значения новой траты локации.
    /// - Parameters:
    ///   - location: Локация траты.
    ///   - preselectedCategory: Предустановленная категория.
    ///   - preselectedSubcategory: Предустановленная подкатегория (определяет категорию, если задана).
    ///   - preselectedPaymentMethod: Предустановленный способ оплаты.
    init(
        forCreateWith location: Location,
        preselectedCategory: ExpenseCategory? = nil,
        preselectedSubcategory: ExpenseSubcategory? = nil,
        preselectedPaymentMethod: PaymentMethod? = nil
    ) {
        let date = CivilDateTime.now.storedDate
        let category = preselectedSubcategory?.category ?? preselectedCategory ?? .defaultValue
        
        self.init(
            location: location,
            expense: nil,
            date: date,
            homeAmount: 0,
            expenseAmount: 0,
            expenseCurrency: location.locationCurrency,
            rateExpenseToHome: location.rateLocationToHome,
            rateExpenseToLocation: 1,
            paymentMethod: preselectedPaymentMethod ?? .card,
            exchangeAdjustment: location.exchangeAdjustment,
            category: category,
            subcategory: preselectedSubcategory ?? .defaultValue(with: category),
            coordinate: nil,
            comment: "",
            isExcludedFromDailySpending: false
        )
    }
    
    /// Создает черновик общей траты в домашней валюте поездки.
    /// - Parameters:
    ///   - trip: Поездка общей траты.
    ///   - preselectedPaymentMethod: Предустановленный способ оплаты.
    ///   - exchangeAdjustment: Корректировка для новой траты из настроек приложения.
    init(
        forCreateWith trip: Trip,
        preselectedPaymentMethod: PaymentMethod? = nil,
        exchangeAdjustment: Double = 0
    ) {
        self.init(
            location: nil, trip: trip, expense: nil,
            date: CivilDateTime.now.storedDate,
            homeAmount: 0, expenseAmount: 0, expenseCurrency: trip.homeCurrency,
            rateExpenseToHome: 1, rateExpenseToLocation: 1,
            paymentMethod: preselectedPaymentMethod ?? .card,
            exchangeAdjustment: exchangeAdjustment,
            category: .defaultValue, subcategory: .defaultValue(with: .defaultValue),
            coordinate: nil, comment: "", isExcludedFromDailySpending: false
        )
    }

    /// Подготавливает поля существующей траты; возвращает nil, если единственный владелец недоступен.
    /// - Parameter expense: Редактируемая трата.
    init?(forEdit expense: Expense) {
        guard expense.owningTrip != nil else { return nil }

        self.init(
            location: expense.location,
            trip: expense.trip,
            expense: expense,
            date: expense.civilDateTime.storedDate,
            homeAmount: expense.homeAmount,
            expenseAmount: expense.amount(in: .expense),
            expenseCurrency: expense.expenseCurrency,
            rateExpenseToHome: expense.rateExpenseToHome,
            rateExpenseToLocation: expense.rateExpenseToLocation,
            paymentMethod: expense.paymentMethod,
            exchangeAdjustment: expense.exchangeAdjustment,
            category: expense.category,
            subcategory: expense.subcategory,
            coordinate: expense.coordinate,
            comment: expense.comment ?? "",
            isExcludedFromDailySpending: expense.isExcludedFromDailySpending
        )
    }
    
    /// Создает новую трату из исходной в пределах одной поездки, сохраняя известные курсы.
    /// - Parameters:
    ///   - source: Копируемая трата.
    ///   - location: Выбранная локация той же поездки.
    init?(
        copying source: Expense,
        to location: Location
    ) {
        guard let trip = source.owningTrip, !location.isDeleted, location.trip === trip else { return nil }

        let hasSameLocationCurrency = source.locationCurrency == location.locationCurrency
        let locationRate: Double
        if hasSameLocationCurrency {
            locationRate = source.rateExpenseToLocation
        } else if location.locationCurrency == source.homeCurrency {
            locationRate = source.rateExpenseToHome
        } else if location.locationCurrency == source.expenseCurrency {
            locationRate = 1
        } else {
            locationRate = 0
        }

        self.init(
            location: location,
            expense: nil,
            date: source.civilDateTime.storedDate,
            homeAmount: source.homeAmount,
            expenseAmount: source.amount(in: .expense),
            expenseCurrency: source.expenseCurrency,
            rateExpenseToHome: source.rateExpenseToHome,
            rateExpenseToLocation: locationRate,
            paymentMethod: source.paymentMethod,
            exchangeAdjustment: source.exchangeAdjustment,
            category: source.category,
            subcategory: source.subcategory,
            coordinate: source.coordinate,
            comment: source.comment ?? "",
            isExcludedFromDailySpending: source.isExcludedFromDailySpending
        )
        copiedDateMetadata = ExpenseCopyDateMetadata(source)
        needsDestinationLocationRate = !hasSameLocationCurrency && locationRate == 0
    }

    /// Копирует трату в общие траты той же поездки с сохранением курса и метаданных даты.
    /// - Parameters:
    ///   - source: Исходная трата локации или поездки.
    ///   - trip: Поездка исходной траты.
    init?(
        copying source: Expense,
        to trip: Trip
    ) {
        guard source.owningTrip === trip, !trip.isDeleted else { return nil }
        self.init(
            location: nil, trip: trip, expense: nil,
            date: source.civilDateTime.storedDate,
            homeAmount: source.homeAmount, expenseAmount: source.amount(in: .expense),
            expenseCurrency: source.expenseCurrency,
            rateExpenseToHome: source.rateExpenseToHome, rateExpenseToLocation: source.rateExpenseToHome,
            paymentMethod: source.paymentMethod, exchangeAdjustment: source.exchangeAdjustment,
            category: source.category, subcategory: source.subcategory,
            coordinate: source.coordinate, comment: source.comment ?? "",
            isExcludedFromDailySpending: false
        )
        copiedDateMetadata = ExpenseCopyDateMetadata(source)
    }

    /// Создает черновик переноса в локацию, сохраняя исходную запись до подтверждения.
    /// - Parameters:
    ///   - source: Переносимая трата.
    ///   - location: Целевая локация той же поездки.
    init?(
        moving source: Expense,
        to location: Location
    ) {
        self.init(copying: source, to: location)
        moveContext = ExpenseMoveContext(source, to: location)
    }

    /// Создает черновик переноса в общие траты без изменения исходной записи.
    /// - Parameters:
    ///   - source: Переносимая трата локации.
    ///   - trip: Поездка исходной траты.
    init?(
        moving source: Expense,
        to trip: Trip
    ) {
        self.init(copying: source, to: trip)
        moveContext = ExpenseMoveContext(source, trip: trip)
    }

    /// Собирает исходные значения черновика без конвертеров, запросов курсов и записи моделей.
    /// - Parameters:
    ///   - location: Родительская локация или nil для общей траты.
    ///   - trip: Поездка общей траты или nil для траты локации.
    ///   - expense: Исходная трата или nil при создании.
    ///   - date: Гражданские дата и время в формате хранения.
    ///   - homeAmount: Начальная сумма в домашней валюте.
    ///   - expenseAmount: Начальная сумма в валюте траты.
    ///   - expenseCurrency: Валюта траты.
    ///   - rateExpenseToHome: Начальный курс к домашней валюте.
    ///   - rateExpenseToLocation: Начальный курс к валюте локации.
    ///   - paymentMethod: Способ оплаты.
    ///   - exchangeAdjustment: Начальная корректировка курса.
    ///   - category: Категория траты.
    ///   - subcategory: Подкатегория траты.
    ///   - coordinate: Место траты.
    ///   - comment: Начальный комментарий.
    ///   - isExcludedFromDailySpending: Начальное исключение из дневных трат.
    private init(
        location: Location?,
        trip: Trip? = nil,
        expense: Expense?,
        date: Date,
        homeAmount: Double,
        expenseAmount: Double,
        expenseCurrency: Currency,
        rateExpenseToHome: Double,
        rateExpenseToLocation: Double,
        paymentMethod: PaymentMethod,
        exchangeAdjustment: Double,
        category: ExpenseCategory,
        subcategory: ExpenseSubcategory,
        coordinate: Coordinate?,
        comment: String,
        isExcludedFromDailySpending: Bool
    ) {
        self.location = location
        self.trip = trip
        self.expense = expense
        self.date = date
        self.homeAmount = homeAmount
        self.expenseAmount = expenseAmount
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
