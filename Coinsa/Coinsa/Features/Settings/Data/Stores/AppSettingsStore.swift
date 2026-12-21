//
//  AppSettingsStore.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 08.03.2026.
//

import Foundation
import SwiftData

/// Хранилище настроек приложения.
@MainActor
@Observable
final class AppSettingsStore {
    // MARK: - Зависимости
    
    private let userDefaultsManager: UserDefaultsSettingsManager
    
    // MARK: - Параметры учета
    
    var homeCurrency: Currency {
        didSet { userDefaultsManager.homeCurrency = homeCurrency }
    }
    
    var exchangeAdjustment: Double {
        didSet { userDefaultsManager.exchangeAdjustment = exchangeAdjustment }
    }

    var cacheExchangeRates: Bool {
        didSet { userDefaultsManager.cacheExchangeRates = cacheExchangeRates }
    }
    
    // MARK: - Автозагрузка/определение данных
    
    var fetchExpenseExchangeRateOnline: Bool {
        didSet { userDefaultsManager.fetchExpenseExchangeRateOnline = fetchExpenseExchangeRateOnline }
    }
    
    var detectPlaceOfExpense: Bool {
        didSet { userDefaultsManager.detectPlaceOfExpense = detectPlaceOfExpense }
    }
    
    // MARK: - Экран «Сегодня»

    var showsLocationBudgetOnOverspend: Bool {
        didSet { userDefaultsManager.showsLocationBudgetOnOverspend = showsLocationBudgetOnOverspend }
    }

    var todayBudgetOverspendThreshold: Double {
        didSet { userDefaultsManager.todayBudgetOverspendThreshold = todayBudgetOverspendThreshold }
    }

    var usesAdaptiveTodayBudget: Bool {
        didSet { userDefaultsManager.usesAdaptiveTodayBudget = usesAdaptiveTodayBudget }
    }

    // MARK: - Оформление
    
    var appAppearance: AppAppearance {
        didSet { userDefaultsManager.appAppearance = appAppearance }
    }

    var isHapticFeedbackEnabled: Bool {
        didSet { userDefaultsManager.isHapticFeedbackEnabled = isHapticFeedbackEnabled }
    }
    
    var isFloatingButtonOnLeft: Bool {
        didSet { userDefaultsManager.isFloatingButtonOnLeft = isFloatingButtonOnLeft }
    }
    
    // MARK: - Сохраненный выбор
    
    var selectedLocationID: UUID? {
        didSet { userDefaultsManager.selectedLocationID = selectedLocationID }
    }
    
    var selectedPaymentMethod: PaymentMethod {
        didSet { userDefaultsManager.selectedPaymentMethod = selectedPaymentMethod }
    }
    
    var converterBaseCurrency: Currency {
        didSet { userDefaultsManager.converterBaseCurrency = converterBaseCurrency }
    }

    var converterQuoteCurrency: Currency {
        didSet { userDefaultsManager.converterQuoteCurrency = converterQuoteCurrency }
    }

    var converterAmount: Double {
        didSet { userDefaultsManager.converterAmount = converterAmount }
    }
    
    // MARK: - Инициализация
    
    /// Создает хранилище настроек, загружая значения из переданного UserDefaults.
    /// - Parameter defaults: Хранилище настроек; для превью и проверок используется отдельный suite.
    init(defaults: UserDefaults = .standard) {
        self.userDefaultsManager = UserDefaultsSettingsManager(defaults: defaults)
        self.homeCurrency = userDefaultsManager.homeCurrency
        self.exchangeAdjustment = userDefaultsManager.exchangeAdjustment
        self.cacheExchangeRates = userDefaultsManager.cacheExchangeRates
        self.fetchExpenseExchangeRateOnline = userDefaultsManager.fetchExpenseExchangeRateOnline
        self.detectPlaceOfExpense = userDefaultsManager.detectPlaceOfExpense
        self.showsLocationBudgetOnOverspend = userDefaultsManager.showsLocationBudgetOnOverspend
        self.todayBudgetOverspendThreshold = userDefaultsManager.todayBudgetOverspendThreshold
        self.usesAdaptiveTodayBudget = userDefaultsManager.usesAdaptiveTodayBudget
        self.appAppearance = userDefaultsManager.appAppearance
        self.isHapticFeedbackEnabled = userDefaultsManager.isHapticFeedbackEnabled
        self.isFloatingButtonOnLeft = userDefaultsManager.isFloatingButtonOnLeft
        self.selectedLocationID = userDefaultsManager.selectedLocationID
        self.selectedPaymentMethod = userDefaultsManager.selectedPaymentMethod
        self.converterBaseCurrency = userDefaultsManager.converterBaseCurrency
        self.converterQuoteCurrency = userDefaultsManager.converterQuoteCurrency
        self.converterAmount = userDefaultsManager.converterAmount
    }
}
