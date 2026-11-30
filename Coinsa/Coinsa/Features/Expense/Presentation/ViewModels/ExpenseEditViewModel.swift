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
    
    private var initialSnapshot: ExpenseEditorSnapshot
    private var hasLoadedInitialRates = false
    private var amountInputSide: CurrencyPairSide = .quote
    private var copiedDateMetadata: ExpenseCopyDateMetadata?
    private var moveContext: ExpenseMoveContext?
    private(set) var needsDestinationLocationRate = false

    private var snapshot: ExpenseEditorSnapshot {
        ExpenseEditorSnapshot(
            date: date,
            homeAmount: homeAmount,
            expenseCurrency: expenseCurrency,
            rateExpenseToHome: storedRateExpenseToHome,
            rateExpenseToLocation: storedRateExpenseToLocation,
            paymentMethod: paymentMethod,
            exchangeAdjustment: exchangeAdjustment,
            category: category,
            subcategory: subcategory,
            coordinate: coordinate,
            comment: comment,
            isExcludedFromDailySpending: isExcludedFromDailySpending
        )
    }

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
        snapshot != initialSnapshot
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
        let draft = ExpenseEditorDraft(
            forCreateWith: location,
            preselectedCategory: preselectedCategory,
            preselectedSubcategory: preselectedSubcategory,
            preselectedPaymentMethod: preselectedPaymentMethod
        )
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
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
        let draft = ExpenseEditorDraft(
            forCreateWith: trip,
            preselectedPaymentMethod: preselectedPaymentMethod,
            exchangeAdjustment: exchangeAdjustment
        )
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
    }

    /// Создает черновик существующей траты; возвращает nil, если единственный владелец недоступен.
    /// - Parameters:
    ///   - expense: Редактируемая трата.
    ///   - exchangeRateProvider: Общий провайдер курсов для обоих конвертеров; при nil используется Hexarate.
    convenience init?(
        forEdit expense: Expense,
        exchangeRateProvider: ExchangeRateProvider? = nil
    ) {
        guard let draft = ExpenseEditorDraft(forEdit: expense) else { return nil }
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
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
        guard let draft = ExpenseEditorDraft(copying: source, to: location) else { return nil }
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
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
        guard let draft = ExpenseEditorDraft(copying: source, to: trip) else { return nil }
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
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
        guard let draft = ExpenseEditorDraft(moving: source, to: location) else { return nil }
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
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
        guard let draft = ExpenseEditorDraft(moving: source, to: trip) else { return nil }
        self.init(draft: draft, exchangeRateProvider: exchangeRateProvider)
    }

    /// Создает состояние редактора, конвертеры и исходный снимок из подготовленных значений.
    /// - Parameters:
    ///   - draft: Подготовленные значения и метаданные режима редактора.
    ///   - exchangeRateProvider: Общий провайдер обоих конвертеров; при nil используется Hexarate.
    private init(draft: ExpenseEditorDraft, exchangeRateProvider: ExchangeRateProvider?) {
        self.location = draft.location
        self.trip = draft.trip
        self.expense = draft.expense
        self.date = draft.date
        self.paymentMethod = draft.paymentMethod
        self.exchangeAdjustment = draft.exchangeAdjustment
        self.category = draft.category
        self.subcategory = draft.subcategory
        self.coordinate = draft.coordinate
        self.comment = draft.comment
        self.isExcludedFromDailySpending = draft.isExcludedFromDailySpending
        copiedDateMetadata = draft.copiedDateMetadata
        moveContext = draft.moveContext
        needsDestinationLocationRate = draft.needsDestinationLocationRate
        
        let provider = exchangeRateProvider ?? ExchangeRateProvider(service: HexarateService())
        let homeCurrency = draft.location?.homeCurrency ?? draft.trip?.homeCurrency ?? .defaultValue
        initialHomeCurrency = homeCurrency
        let locationCurrency = draft.location?.locationCurrency ?? homeCurrency
        let normalizedRateExpenseToHome = draft.expenseCurrency == homeCurrency ? 1 : draft.rateExpenseToHome
        let normalizedRateExpenseToLocation = draft.location == nil ? normalizedRateExpenseToHome
            : (draft.expenseCurrency == locationCurrency ? 1 : draft.rateExpenseToLocation)
        
        self.homeCurrencyConverter = CurrencyConverter(
            exchangeRateProvider: provider,
            baseCurrency: homeCurrency,
            quoteCurrency: draft.expenseCurrency,
            rateQuoteToBase: normalizedRateExpenseToHome,
            exchangeAdjustment: draft.exchangeAdjustment
        )
        
        self.locationCurrencyConverter = CurrencyConverter(
            exchangeRateProvider: provider,
            baseCurrency: locationCurrency,
            quoteCurrency: draft.expenseCurrency,
            rateQuoteToBase: normalizedRateExpenseToLocation,
            exchangeAdjustment: 0
        )
        
        self.amountManager = AmountManager(
            converter: homeCurrencyConverter,
            baseAmount: draft.homeAmount,
            quoteAmount: draft.expenseAmount
        )
        
        initialSnapshot = ExpenseEditorSnapshot(
            date: draft.date,
            homeAmount: draft.homeAmount,
            expenseCurrency: draft.expenseCurrency,
            rateExpenseToHome: normalizedRateExpenseToHome,
            rateExpenseToLocation: normalizedRateExpenseToLocation,
            paymentMethod: draft.paymentMethod,
            exchangeAdjustment: draft.exchangeAdjustment,
            category: draft.category,
            subcategory: draft.subcategory,
            coordinate: draft.coordinate,
            comment: draft.comment,
            isExcludedFromDailySpending: draft.isExcludedFromDailySpending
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
        initialSnapshot = ExpenseEditorSnapshot(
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
