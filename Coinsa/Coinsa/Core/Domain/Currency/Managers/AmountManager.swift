//
//  AmountManager.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 09.04.2026.
//

import Observation

/// Менеджер для управления суммами в основной и котируемой валютах с автоматической конвертацией.
@MainActor
@Observable
final class AmountManager {
    // MARK: - Хранимые свойства
    
    private let converter: CurrencyConverter

    private(set) var baseAmount: Double
    private(set) var quoteAmount: Double
    
    // MARK: - Инициализация
    
    /// Создает менеджер сумм.
    /// - Parameters:
    ///   - converter: Конвертер валют.
    ///   - baseAmount: Начальная сумма в основной валюте. По умолчанию `0`.
    ///   - quoteAmount: Начальная сумма в котируемой валюте. По умолчанию `0`.
    init(converter: CurrencyConverter, baseAmount: Double = 0, quoteAmount: Double = 0) {
        self.converter = converter
        self.baseAmount = baseAmount
        self.quoteAmount = quoteAmount
    }
    
    // MARK: - Публичные методы
    
    /// Возвращает сумму в указанной валюте.
    /// - Parameter currencyPairSide: Валюта.
    /// - Returns: Сумма в запрошенной валюте.
    func amount(for currencyPairSide: CurrencyPairSide) -> Double {
        switch currencyPairSide {
        case .base: baseAmount
        case .quote: quoteAmount
        }
    }
    
    /// Обновляет сумму в указанной валюте, автоматически пересчитывая значение в другой валюте.
    /// - Parameters:
    ///   - newValue: Новое значение суммы.
    ///   - currencyPairSide: Валюта, в которой задается новое значение.
    ///   - useExchangeAdjustment: Применять корректировку курса при пересчете суммы.
    func updateAmount(_ newValue: Double, for currencyPairSide: CurrencyPairSide, useExchangeAdjustment: Bool = true) {
        switch currencyPairSide {
        case .base:
            baseAmount = newValue
            quoteAmount = converter.convertToQuote(
                fromBase: newValue,
                useExchangeAdjustment: useExchangeAdjustment
            )
        case .quote:
            quoteAmount = newValue
            baseAmount = converter.convertToBase(
                fromQuote: newValue,
                useExchangeAdjustment: useExchangeAdjustment
            )
        }
    }
    
    /// Обновляет только сумму в основной валюте (пересчитывает котируемую).
    /// - Parameters:
    ///   - newValue: Новое значение в основной валюте.
    ///   - useExchangeAdjustment: Применять корректировку курса при пересчете суммы.
    func updateBaseAmount(_ newValue: Double, useExchangeAdjustment: Bool = true) {
        baseAmount = newValue
        quoteAmount = converter.convertToQuote(fromBase: newValue, useExchangeAdjustment: useExchangeAdjustment)
    }
    
    /// Обновляет только сумму в котируемой валюте (пересчитывает основную).
    /// - Parameters:
    ///   - newValue: Новое значение в котируемой валюте.
    ///   - useExchangeAdjustment: Применять корректировку курса при пересчете суммы.
    func updateQuoteAmount(_ newValue: Double, useExchangeAdjustment: Bool = true) {
        quoteAmount = newValue
        baseAmount = converter.convertToBase(fromQuote: newValue, useExchangeAdjustment: useExchangeAdjustment)
    }
    
    /// Обновляет суммы после изменения курса обмена.
    /// - Parameters:
    ///   - currencyPairSide: Валюта, значение которой остается неизменным при пересчете.
    ///   - useExchangeAdjustment: Применять корректировку курса при пересчете суммы.
    func updateFromRateChange(for currencyPairSide: CurrencyPairSide, useExchangeAdjustment: Bool = true) {
        let currentAmount = amount(for: currencyPairSide)
        updateAmount(currentAmount, for: currencyPairSide, useExchangeAdjustment: useExchangeAdjustment)
    }
    
    /// Сбрасывает обе суммы в ноль.
    func reset() {
        baseAmount = 0
        quoteAmount = 0
    }
}
