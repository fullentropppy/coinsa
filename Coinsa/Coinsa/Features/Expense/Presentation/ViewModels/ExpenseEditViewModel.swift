//
//  ExpenseEditViewModel.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 24.03.2026.
//

import CoreLocation
import Foundation
import Observation
import SwiftData

/// ViewModel для экрана создания/редактирования траты.
@MainActor
@Observable
final class ExpenseEditViewModel: Identifiable {
    // MARK: - Зависимости
    
    private let homeCurrencyConverter: CurrencyConverter
    private let locationCurrencyConverter: CurrencyConverter
    private let amountManager: AmountManager
    
    let expense: Expense?
    let location: Location?
    let trip: Trip?
    private let initialHomeCurrency: Currency
    
    // MARK: - Внутреннее состояние
    
    private var initialSnapshot: Snapshot
    private var hasLoadedInitialRates = false
    private var amountInputSide: CurrencyPairSide = .quote
    private var copiedDateMetadata: ExpenseCopyDateMetadata?
    private var moveContext: ExpenseMoveContext?
    private(set) var needsDestinationLocationRate = false

    private var calculationContext: ExpenseCalculationContext {
        ExpenseCalculationContext(
            homeAmount: homeAmount,
            homeCurrency: homeCurrency,
            expenseCurrency: expenseCurrency,
            rateExpenseToHome: rateExpenseToHome,
            rateExpenseToLocation: rateExpenseToLocation,
            paymentMethod: paymentMethod,
            exchangeAdjustment: exchangeAdjustment
        )
    }
    
    // MARK: - Состояние UI. Общее поведение и оформление
    
    var isGeneralExpense: Bool {
        location == nil && trip != nil
    }

    var isEdit: Bool {
        expense != nil
    }

    var isCopy: Bool {
        copiedDateMetadata != nil && !isMove
    }
    
    var isMove: Bool {
        moveContext != nil
    }

    var isExpenseHomeCurrency: Bool {
        expenseCurrency == homeCurrency
    }
    
    var isExpenseLocationCurrency: Bool {
        expenseCurrency == locationCurrency
    }
    
    var isLocationHomeCurrency: Bool {
        homeCurrency == locationCurrency
    }
    
    var showsRateExpenseToBase: Bool {
        !isExpenseHomeCurrency
    }
    
    var showsRateExpenseToLocation: Bool {
        !isExpenseLocationCurrency && !isLocationHomeCurrency
    }
    
    var navigationTitle: LocalizedStringResource {
        isEdit || isMove ? .expenseNavigationTitleEdit : .expenseNavigationTitleCreate
    }
    
    var hasChanges: Bool {
        Snapshot(viewModel: self) != initialSnapshot
    }
    
    var canSave: Bool {
        validationMessage == nil
    }

    var validationMessage: LocalizedStringResource? {
        if homeAmount <= 0 {
            .validationAmountRequired
        } else if showsRateExpenseToBase && rateExpenseToHome <= 0
            || showsRateExpenseToLocation && rateExpenseToLocation <= 0 {
            .validationExchangeRateRequired
        } else {
            nil
        }
    }
    
    var homeCurrency: Currency {
        initialHomeCurrency
    }
    
    var locationCurrency: Currency {
        location?.locationCurrency ?? homeCurrency
    }
    
    var expenseCurrency: Currency {
        homeCurrencyConverter.quoteCurrency
    }
    
    // MARK: - Состояние UI. Общие данные
    
    var date: Date

    var timeZone: TimeZone {
        if let expense, CivilDateTime(date) == CivilDateTime(initialSnapshot.date) {
            expense.timeZone
        } else if let copiedDateMetadata, CivilDateTime(date) == copiedDateMetadata.civilDateTime {
            copiedDateMetadata.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? .current
        } else {
            .current
        }
    }
    
    var category: ExpenseCategory
    var subcategory: ExpenseSubcategory
    var coordinate: Coordinate?
    var comment: String
    var isExcludedFromDailySpending: Bool
    
    // MARK: - Состояние UI. Сумма
    
    var amountInputPlaceholder: String? {
        if showsRateExpenseToBase && rateExpenseToHome <= 0
            || showsRateExpenseToLocation && rateExpenseToLocation <= 0 {
            nil
        } else {
            String(localized: .expenseAmountPlaceholder)
        }
    }
    
    var homeAmount: Double {
        get { amountManager.baseAmount }
        set { amountManager.updateBaseAmount(newValue, useExchangeAdjustment: useExchangeAdjustment) }
    }
    
    var expenseAmount: Double {
        get { amountManager.quoteAmount }
        set { amountManager.updateQuoteAmount(newValue, useExchangeAdjustment: useExchangeAdjustment) }
    }
    
    // MARK: - Состояние UI. Курс обмена
    
    var rateExpenseToHome: Double {
        get { homeCurrencyConverter.rateQuoteToBase }
        set { homeCurrencyConverter.updateRate(newValue) }
    }
    
    var rateExpenseToLocation: Double {
        get { isGeneralExpense ? rateExpenseToHome : locationCurrencyConverter.rateQuoteToBase }
        set { locationCurrencyConverter.updateRate(newValue) }
    }
    
    var isRateExpenseToBaseLoading: Bool {
        homeCurrencyConverter.isRateLoading
    }
    
    var isRateExpenseToLocationLoading: Bool {
        locationCurrencyConverter.isRateLoading
    }
    
    var rateLoadingError: ExchangeRateLoadingError? {
        get { homeCurrencyConverter.rateLoadingError ?? locationCurrencyConverter.rateLoadingError }
        set {
            homeCurrencyConverter.rateLoadingError = newValue
            locationCurrencyConverter.rateLoadingError = newValue
        }
    }
    
    var adjustedRateDescription: LocalizedStringResource? {
        guard useExchangeAdjustment && exchangeAdjustment > 0 else {
            return nil
        }
        
        if isExpenseLocationCurrency || isLocationHomeCurrency {
            return .expenseAdjustedExchangeRateShort(
                expenseCurrencyCode: expenseCurrency.code,
                effectiveRateExpenseToHome: calculationContext
                    .exchangeRate(from: .expense, to: .home, using: .effective)
                    .numberFormat(fractionLength: 4),
                homeCurrencyCode: homeCurrency.code
            )
        } else {
            return .expenseAdjustedExchangeRateShortDouble(
                expenseCurrencyCode: expenseCurrency.code,
                effectiveRateExpenseToHome: calculationContext
                    .exchangeRate(from: .expense, to: .home, using: .effective)
                    .numberFormat(fractionLength: 4),
                homeCurrencyCode: homeCurrency.code,
                effectiveRateExpenseToLocation: calculationContext
                    .exchangeRate(from: .expense, to: .location, using: .effective)
                    .numberFormat(fractionLength: 4),
                locationCurrencyCode: locationCurrency.code
            )
        }
    }
    
    // MARK: - Состояние UI. Оплата
    
    var paymentMethod: PaymentMethod
    var exchangeAdjustment: Double
    
    var useExchangeAdjustment: Bool {
        !isExpenseHomeCurrency && paymentMethod == .card
    }
    
    // MARK: - Инициализация
    
    /// Создает ViewModel для новой траты.
    /// - Parameters:
    ///   - location: Локация траты.
    ///   - preselectedCategory: Предустановленная категория.
    ///   - preselectedSubcategory: Предустановленная подкатегория (определяет категорию, если задана).
    ///   - preselectedPaymentMethod: Предустановленный способ оплаты.
    ///   - exchangeRateProvider: Общий провайдер курсов для обоих конвертеров; при nil используется Hexarate.
    convenience init(
        forCreateWith location: Location,
        preselectedCategory: ExpenseCategory? = nil,
        preselectedSubcategory: ExpenseSubcategory? = nil,
        preselectedPaymentMethod: PaymentMethod? = nil,
        exchangeRateProvider: ExchangeRateProvider? = nil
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
            isExcludedFromDailySpending: false,
            exchangeRateProvider: exchangeRateProvider
        )
    }
    
    /// Создает черновик общей траты в домашней валюте поездки.
    /// - Parameters:
    ///   - trip: Поездка общей траты.
    ///   - preselectedPaymentMethod: Предустановленный способ оплаты.
    ///   - exchangeAdjustment: Корректировка для новой траты из настроек приложения.
    ///   - exchangeRateProvider: Провайдер курсов или nil для Hexarate.
    convenience init(
        forCreateWith trip: Trip,
        preselectedPaymentMethod: PaymentMethod? = nil,
        exchangeAdjustment: Double = 0,
        exchangeRateProvider: ExchangeRateProvider? = nil
    ) {
        self.init(
            location: nil, trip: trip, expense: nil,
            date: CivilDateTime.now.storedDate,
            homeAmount: 0, expenseAmount: 0, expenseCurrency: trip.homeCurrency,
            rateExpenseToHome: 1, rateExpenseToLocation: 1,
            paymentMethod: preselectedPaymentMethod ?? .card,
            exchangeAdjustment: exchangeAdjustment,
            category: .defaultValue, subcategory: .defaultValue(with: .defaultValue),
            coordinate: nil, comment: "", isExcludedFromDailySpending: false,
            exchangeRateProvider: exchangeRateProvider
        )
    }

    /// Создает черновик существующей траты; возвращает nil, если единственный владелец недоступен.
    /// - Parameters:
    ///   - expense: Редактируемая трата.
    ///   - exchangeRateProvider: Общий провайдер курсов для обоих конвертеров; при nil используется Hexarate.
    convenience init?(
        forEdit expense: Expense,
        exchangeRateProvider: ExchangeRateProvider? = nil
    ) {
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
            isExcludedFromDailySpending: expense.isExcludedFromDailySpending,
            exchangeRateProvider: exchangeRateProvider
        )
    }
    
    /// Создает новую трату из исходной в пределах одной поездки, сохраняя известные курсы.
    /// - Parameters:
    ///   - source: Копируемая трата.
    ///   - location: Выбранная локация той же поездки.
    ///   - exchangeRateProvider: Провайдер недостающего курса или nil для Hexarate.
    convenience init?(
        copying source: Expense,
        to location: Location,
        exchangeRateProvider: ExchangeRateProvider? = nil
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
            isExcludedFromDailySpending: source.isExcludedFromDailySpending,
            exchangeRateProvider: exchangeRateProvider
        )
        copiedDateMetadata = ExpenseCopyDateMetadata(source)
        needsDestinationLocationRate = !hasSameLocationCurrency && locationRate == 0
    }

    /// Копирует трату в общие траты той же поездки с сохранением курса и метаданных даты.
    /// - Parameters:
    ///   - source: Исходная трата локации или поездки.
    ///   - trip: Поездка исходной траты.
    ///   - exchangeRateProvider: Провайдер курсов или nil для Hexarate.
    convenience init?(
        copying source: Expense,
        to trip: Trip,
        exchangeRateProvider: ExchangeRateProvider? = nil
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
            isExcludedFromDailySpending: false,
            exchangeRateProvider: exchangeRateProvider
        )
        copiedDateMetadata = ExpenseCopyDateMetadata(source)
    }

    /// Создает черновик переноса в локацию, сохраняя исходную запись до подтверждения.
    /// - Parameters:
    ///   - source: Переносимая трата.
    ///   - location: Целевая локация той же поездки.
    ///   - exchangeRateProvider: Провайдер недостающего курса или nil для Hexarate.
    convenience init?(
        moving source: Expense,
        to location: Location,
        exchangeRateProvider: ExchangeRateProvider? = nil
    ) {
        self.init(copying: source, to: location, exchangeRateProvider: exchangeRateProvider)
        moveContext = ExpenseMoveContext(source, to: location)
    }

    /// Создает черновик переноса в общие траты без изменения исходной записи.
    /// - Parameters:
    ///   - source: Переносимая трата локации.
    ///   - trip: Поездка исходной траты.
    ///   - exchangeRateProvider: Провайдер курсов или nil для Hexarate.
    convenience init?(
        moving source: Expense,
        to trip: Trip,
        exchangeRateProvider: ExchangeRateProvider? = nil
    ) {
        self.init(copying: source, to: trip, exchangeRateProvider: exchangeRateProvider)
        moveContext = ExpenseMoveContext(source, trip: trip)
    }

    /// Создает черновик траты, конвертеры валют и исходный снимок для определения изменений.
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
    ///   - exchangeRateProvider: Общий провайдер курсов для обоих конвертеров или nil для Hexarate.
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
        isExcludedFromDailySpending: Bool,
        exchangeRateProvider: ExchangeRateProvider?
    ) {
        self.location = location
        self.trip = trip
        self.expense = expense
        self.date = date
        self.paymentMethod = paymentMethod
        self.exchangeAdjustment = exchangeAdjustment
        self.category = category
        self.subcategory = subcategory
        self.coordinate = coordinate
        self.comment = comment
        self.isExcludedFromDailySpending = isExcludedFromDailySpending
        
        let provider = exchangeRateProvider ?? ExchangeRateProvider(service: HexarateService())
        let homeCurrency = location?.homeCurrency ?? trip?.homeCurrency ?? .defaultValue
        initialHomeCurrency = homeCurrency
        let locationCurrency = location?.locationCurrency ?? homeCurrency
        let normalizedRateExpenseToHome = expenseCurrency == homeCurrency ? 1 : rateExpenseToHome
        let normalizedRateExpenseToLocation = location == nil ? normalizedRateExpenseToHome
            : (expenseCurrency == locationCurrency ? 1 : rateExpenseToLocation)
        
        self.homeCurrencyConverter = CurrencyConverter(
            exchangeRateProvider: provider,
            baseCurrency: homeCurrency,
            quoteCurrency: expenseCurrency,
            rateQuoteToBase: normalizedRateExpenseToHome,
            exchangeAdjustment: exchangeAdjustment
        )
        
        self.locationCurrencyConverter = CurrencyConverter(
            exchangeRateProvider: provider,
            baseCurrency: locationCurrency,
            quoteCurrency: expenseCurrency,
            rateQuoteToBase: normalizedRateExpenseToLocation,
            exchangeAdjustment: 0
        )
        
        self.amountManager = AmountManager(
            converter: homeCurrencyConverter,
            baseAmount: homeAmount,
            quoteAmount: expenseAmount
        )
        
        initialSnapshot = Snapshot(
            date: date,
            homeAmount: homeAmount,
            expenseCurrency: expenseCurrency,
            rateExpenseToHome: normalizedRateExpenseToHome,
            rateExpenseToLocation: normalizedRateExpenseToLocation,
            paymentMethod: paymentMethod,
            exchangeAdjustment: exchangeAdjustment,
            category: category,
            subcategory: subcategory,
            coordinate: coordinate,
            comment: comment,
            isExcludedFromDailySpending: isExcludedFromDailySpending
        )
    }
    
    // MARK: - Операции с валютой
    
    /// Меняет валюту траты и пересчитывает суммы после обновления курса, сохраняя выбранную сторону ввода.
    /// - Parameters:
    ///   - newCurrency: Новая валюта траты.
    ///   - currencyPairSide: Сторона пары, сумму которой нужно сохранить при пересчете.
    func updateExpenseCurrency(_ newCurrency: Currency, currencyPairSide: CurrencyPairSide) {
        guard newCurrency != expenseCurrency else { return }
        
        homeCurrencyConverter.updateQuoteCurrency(newCurrency) { [weak self] in
            guard let self else { return }
            guard rateExpenseToHome > 0 else { return }
            
            amountManager.updateFromRateChange(
                for: currencyPairSide,
                useExchangeAdjustment: useExchangeAdjustment
            )
        }
        
        if !isGeneralExpense {
            locationCurrencyConverter.updateQuoteCurrency(newCurrency)
        }
    }
    
    /// Возвращает домашнюю валюту или валюту траты для выбранной стороны пары.
    /// - Parameter currencyPairSide: Основная сторона соответствует домашней валюте, котируемая — валюте траты.
    func currency(for currencyPairSide: CurrencyPairSide) -> Currency {
        switch currencyPairSide {
        case .base: homeCurrency
        case .quote: expenseCurrency
        }
    }
    
    // MARK: - Операции с суммой
    
    /// Возвращает сумму черновика для выбранной стороны валютной пары.
    /// - Parameter currencyPairSide: Сторона пары: домашняя валюта или валюта траты.
    func amount(for currencyPairSide: CurrencyPairSide) -> Double {
        amountManager.amount(for: currencyPairSide)
    }
    
    /// Обновляет введенную сумму и пересчитывает вторую сторону с учетом способа оплаты и корректировки.
    /// - Parameters:
    ///   - newValue: Новое значение суммы в валюте ввода.
    ///   - inputCurrency: Сторона пары, в которой пользователь задает сумму.
    func updateAmount(_ newValue: Double, for inputCurrency: CurrencyPairSide) {
        amountInputSide = inputCurrency
        amountManager.updateAmount(
            newValue,
            for: inputCurrency,
            useExchangeAdjustment: useExchangeAdjustment
        )
    }
    
    // MARK: - Операции с курсом обмена
    
    /// Обновляет курс к домашней валюте и пересчитывает суммы при положительном значении курса.
    /// - Parameters:
    ///   - newRate: Новый курс одной единицы валюты траты к домашней валюте.
    ///   - currencyPairSide: Сторона пары, сумму которой нужно сохранить при пересчете.
    func updateRateExpenseToBase(_ newRate: Double, currencyPairSide: CurrencyPairSide) {
        homeCurrencyConverter.updateRate(newRate)
        if newRate > 0 {
            amountManager.updateFromRateChange(
                for: currencyPairSide,
                useExchangeAdjustment: useExchangeAdjustment
            )
        }
    }
    
    /// Обновляет отдельный курс валюты траты к валюте локации.
    /// - Parameter newRate: Новый курс одной единицы валюты траты к валюте локации.
    func updateRateExpenseToLocation(_ newRate: Double) {
        locationCurrencyConverter.updateRate(newRate)
    }
    
    /// Однократно загружает начальные курсы новой траты; при копировании и переносе запрашивает только недостающий курс назначения.
    func loadInitialRateIfNeeded() {
        guard !hasLoadedInitialRates && !isEdit else { return }
        
        hasLoadedInitialRates = true
        if isCopy || isMove {
            if needsDestinationLocationRate {
                requestInitialRateExpenseToLocationIfNeeded()
            }
            return
        }
        requestInitialRateExpenseToBaseIfNeeded()
        requestInitialRateExpenseToLocationIfNeeded()
    }
    
    /// Запрашивает курс к домашней валюте и пересчитывает суммы после успешной загрузки.
    /// - Parameter inputCurrency: Сторона пары, сумму которой нужно сохранить при пересчете.
    func requestRateExpenseToBaseRefresh(for inputCurrency: CurrencyPairSide = .base) {
        homeCurrencyConverter.requestRateRefresh { [weak self] _ in
            guard let self else { return }
            amountManager.updateFromRateChange(
                for: inputCurrency,
                useExchangeAdjustment: useExchangeAdjustment
            )
        }
    }
    
    /// Запрашивает обновление отдельного курса валюты траты к валюте локации.
    func requestRateExpenseToLocationRefresh() {
        locationCurrencyConverter.requestRateRefresh()
    }
    
    /// После начальной загрузки домашнего курса пересчитывает сумму и обновляет снимок, чтобы автоподстановка не считалась правкой.
    private func requestInitialRateExpenseToBaseIfNeeded() {
        guard showsRateExpenseToBase else { return }
        
        homeCurrencyConverter.requestRateRefresh { [weak self] _ in
            guard let self else { return }
            amountManager.updateFromRateChange(
                for: amountInputSide,
                useExchangeAdjustment: useExchangeAdjustment
            )
            syncInitialSnapshotWithCurrentValues()
        }
    }
    
    /// Подгружает необходимый курс локации и отражает автоподстановку в исходном снимке изменений.
    private func requestInitialRateExpenseToLocationIfNeeded() {
        guard showsRateExpenseToLocation else { return }
        
        locationCurrencyConverter.requestRateRefresh { [weak self] _ in
            self?.syncInitialSnapshotWithCurrentValues()
        }
    }

    /// Обновляет в исходном снимке только автоподставленные курсы и место, сохраняя базовые значения остальных полей.
    private func syncInitialSnapshotWithCurrentValues() {
        initialSnapshot = Snapshot(
            date: initialSnapshot.date,
            homeAmount: initialSnapshot.homeAmount,
            expenseCurrency: initialSnapshot.expenseCurrency,
            rateExpenseToHome: rateExpenseToHome,
            rateExpenseToLocation: rateExpenseToLocation,
            paymentMethod: initialSnapshot.paymentMethod,
            exchangeAdjustment: initialSnapshot.exchangeAdjustment,
            category: initialSnapshot.category,
            subcategory: initialSnapshot.subcategory,
            coordinate: coordinate,
            comment: initialSnapshot.comment,
            isExcludedFromDailySpending: initialSnapshot.isExcludedFromDailySpending
        )
    }
    
    // MARK: - Операции с датой

    /// Подставляет текущие гражданские дату и время в черновик траты.
    func updateDateToNow() {
        date = CivilDateTime.now.storedDate
    }

    // MARK: - Операции с категорией
    
    /// Меняет категорию и подставляет соответствующую подкатегорию по умолчанию.
    /// - Parameter newCategory: Новая категория траты.
    func updateCategory(_ newCategory: ExpenseCategory) {
        category = newCategory
        subcategory = .defaultValue(with: category)
    }
    
    // MARK: - Операции с оплатой
    
    /// Меняет способ оплаты и пересчитывает суммы с применимой корректировкой курса.
    /// - Parameters:
    ///   - method: Новый способ оплаты.
    ///   - currencyPairSide: Сторона пары, сумму которой нужно сохранить при пересчете.
    func updatePaymentMethod(_ method: PaymentMethod, currencyPairSide: CurrencyPairSide) {
        paymentMethod = method
        syncExchangeAdjustmentAndRecalculate(currencyPairSide: currencyPairSide)
    }
    
    /// Обновляет корректировку курса и пересчитывает суммы с учетом способа оплаты.
    /// - Parameters:
    ///   - newAdjustment: Новая процентная корректировка курса.
    ///   - currencyPairSide: Сторона пары, сумму которой нужно сохранить при пересчете.
    func updateExchangeAdjustment(_ newAdjustment: Double, currencyPairSide: CurrencyPairSide) {
        exchangeAdjustment = newAdjustment
        syncExchangeAdjustmentAndRecalculate(currencyPairSide: currencyPairSide)
    }
    
    private func syncExchangeAdjustmentAndRecalculate(currencyPairSide: CurrencyPairSide) {
        homeCurrencyConverter.updateExchangeAdjustment(exchangeAdjustment)
        amountManager.updateFromRateChange(for: currencyPairSide, useExchangeAdjustment: useExchangeAdjustment)
    }
    
    // MARK: - Операции с координатами

    /// Заменяет или очищает место траты в черновике.
    /// - Parameter newCoordinate: Новые координаты или nil для удаления места траты.
    func updateCoordinate(_ newCoordinate: Coordinate?) {
        coordinate = newCoordinate
    }

    /// Автоматически подставляет место только новой траты без координат и обновляет исходный снимок изменений.
    /// - Parameter location: Полученная текущая геопозиция.
    func applyResolvedCurrentLocation(_ location: CLLocation) {
        guard !isEdit && !isCopy && !isMove && coordinate == nil else { return }

        coordinate = Coordinate(location)
        syncInitialSnapshotWithCurrentValues()
    }
    
    // MARK: - Операции с хранилищем
    
    private var storedRateExpenseToHome: Double {
        isExpenseHomeCurrency ? 1 : rateExpenseToHome
    }
    
    private var storedRateExpenseToLocation: Double {
        isGeneralExpense ? storedRateExpenseToHome : (isExpenseLocationCurrency ? 1 : rateExpenseToLocation)
    }
    
    /// Сохраняет черновик через репозиторий, выбирая создание, изменение или перенос существующей траты.
    /// - Parameter repository: Репозиторий для проверки и записи траты в текущем контексте.
    func save(using repository: ExpenseRepository) throws {
        if let expense = expense ?? moveContext?.expense {
            try repository.update(
                expense,
                date: date,
                homeAmount: homeAmount,
                expenseCurrency: expenseCurrency,
                rateExpenseToHome: storedRateExpenseToHome,
                rateExpenseToLocation: storedRateExpenseToLocation,
                paymentMethod: paymentMethod,
                exchangeAdjustment: exchangeAdjustment,
                category: category,
                subcategory: subcategory,
                latitude: coordinate?.latitude,
                longitude: coordinate?.longitude,
                horizontalAccuracy: coordinate?.horizontalAccuracy,
                comment: comment,
                isExcludedFromDailySpending: isExcludedFromDailySpending,
                expectedHomeCurrency: homeCurrency,
                moveContext: moveContext
            )
        } else {
            try repository.add(
                date: date,
                homeAmount: homeAmount,
                expenseCurrency: expenseCurrency,
                rateExpenseToHome: storedRateExpenseToHome,
                rateExpenseToLocation: storedRateExpenseToLocation,
                paymentMethod: paymentMethod,
                exchangeAdjustment: exchangeAdjustment,
                category: category,
                subcategory: subcategory,
                location: location,
                trip: trip,
                latitude: coordinate?.latitude,
                longitude: coordinate?.longitude,
                horizontalAccuracy: coordinate?.horizontalAccuracy,
                comment: comment,
                isExcludedFromDailySpending: isExcludedFromDailySpending,
                expectedHomeCurrency: homeCurrency,
                copiedDateMetadata: copiedDateMetadata
            )
        }
    }
}

// MARK: - Внутренние типы

private extension ExpenseEditViewModel {
    struct Snapshot: Equatable {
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
        
        /// Фиксирует текущее состояние редактора, включая сохраняемые курсы обмена.
        /// - Parameter viewModel: Черновик, поля которого участвуют в определении изменений.
        init(viewModel: ExpenseEditViewModel) {
            self.init(
                date: viewModel.date,
                homeAmount: viewModel.homeAmount,
                expenseCurrency: viewModel.expenseCurrency,
                rateExpenseToHome: viewModel.storedRateExpenseToHome,
                rateExpenseToLocation: viewModel.storedRateExpenseToLocation,
                paymentMethod: viewModel.paymentMethod,
                exchangeAdjustment: viewModel.exchangeAdjustment,
                category: viewModel.category,
                subcategory: viewModel.subcategory,
                coordinate: viewModel.coordinate,
                comment: viewModel.comment,
                isExcludedFromDailySpending: viewModel.isExcludedFromDailySpending
            )
        }
        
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
}
