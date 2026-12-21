//
//  TodaySummaryCalculator.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 13.11.2026.
//

import Foundation
import SwiftData

/// Подготавливает сводку локации и список дня с общими тратами ее поездки.
enum TodaySummaryCalculator {
    // MARK: - Методы

    /// Рассчитывает сводку и подготавливает список трат и быстрые подкатегории одного дня.
    /// - Parameters:
    ///   - location: Локация с бюджетом, валютами и историей трат; сохраненные значения не изменяются.
    ///   - day: Календарный день для фильтрации гражданских дат трат и расчета оставшихся дней.
    ///   - usesAdaptiveBudget: Распределять доступный бюджет по весам оставшихся дней с учетом пересечений локаций одной поездки.
    ///   - showsLocationBudgetOnOverspend: Разрешает переключение бюджета и остатка на всю локацию при перерасходе дневных трат без признака исключения.
    ///   - overspendThreshold: Допустимое превышение дневного бюджета в процентах от 0 до 100; переключение требует строгого превышения порога.
    /// - Returns: Сводка дневных трат локации без исключенных сумм, список с общими тратами ее поездки и быстрые подкатегории по истории локации.
    static func calculate(
        for location: Location,
        on day: PlainDate,
        usesAdaptiveBudget: Bool,
        showsLocationBudgetOnOverspend: Bool,
        overspendThreshold: Double
    ) -> TodaySummary {
        let todayRange = day.startOfDay...day.endOfDay
        let isHomeLocation = location.homeCurrency == location.locationCurrency
        var todayExpenses: [Expense] = []
        var subcategoryCounts: [ExpenseSubcategory: Int] = [:]
        var todayHomeAmount = 0.0
        var reservedHomeAmount = 0.0
        var totalHomeAmount = 0.0

        for expense in location.expenses ?? [] {
            let date = expense.civilDateTime.storedDate
            let isToday = todayRange.contains(date)
            let homeAmount = expense.amount(in: .home)
            subcategoryCounts[expense.subcategory, default: 0] += 1
            totalHomeAmount += homeAmount

            if isToday {
                todayExpenses.append(expense)
            }

            if isToday && !expense.isExcludedFromDailySpending {
                todayHomeAmount += homeAmount
            } else {
                reservedHomeAmount += homeAmount
            }
        }

        if let trip = location.trip {
            todayExpenses += (trip.generalExpenses ?? []).filter {
                $0.isGeneralExpense && $0.owningTrip === trip && todayRange.contains($0.civilDateTime.storedDate)
            }
        }
        todayExpenses.sort {
            if $0.civilDateTime != $1.civilDateTime { return $0.civilDateTime > $1.civilDateTime }
            return $0.id.uuidString < $1.id.uuidString
        }

        var budgetHomeAmount = location.calculateDailyBudgetAmount(on: day, reservedHomeExpensesAmount: reservedHomeAmount)
        if usesAdaptiveBudget {
            budgetHomeAmount *= dailyBudgetMultiplier(for: location, on: day)
        }
        let switchLimit = max(0, budgetHomeAmount) * (1 + overspendThreshold / 100)
        let comparisonTolerance = max(todayHomeAmount.ulp, switchLimit.ulp) * 8
        let showsLocationBudget = showsLocationBudgetOnOverspend
            && location.hasBudget
            && budgetHomeAmount.isFinite
            && todayHomeAmount.isFinite
            && overspendThreshold.isFinite
            && (0...100).contains(overspendThreshold)
            && switchLimit.isFinite
            && todayHomeAmount - switchLimit > comparisonTolerance

        if showsLocationBudget {
            budgetHomeAmount = location.budget
        }

        let homeAmountBalance = budgetHomeAmount - (showsLocationBudget ? totalHomeAmount : todayHomeAmount)
        let conversion = location.currencyConversion

        let summaryData = EventSummaryData(
            badgeProvider: Location.self,
            dateRangeProvider: location,
            budgetTitle: showsLocationBudget ? .amountBudgetLocation : .amountBudget,
            budgetHomeAmount: budgetHomeAmount,
            expensesHomeAmount: todayHomeAmount,
            homeCurrency: location.homeCurrency,
            budgetLocationAmount: isHomeLocation ? nil : conversion.locationAmount(forHomeAmount: budgetHomeAmount),
            expensesLocationAmount: isHomeLocation ? nil : conversion.locationAmount(forHomeAmount: todayHomeAmount),
            locationCurrency: location.locationCurrency,
            homeAmountBalance: homeAmountBalance,
            locationAmountBalance: isHomeLocation ? nil : conversion.locationAmount(forHomeAmount: homeAmountBalance)
        )

        return TodaySummary(
            data: summaryData,
            expenses: todayExpenses,
            quickExpenseSubcategories: QuickExpenseSubcategories.select(from: subcategoryCounts)
        )
    }

    // MARK: - Приватные методы

    /// Нормализует вес выбранного дня относительно всех оставшихся дней локации.
    /// - Parameters:
    ///   - location: Локация, бюджет которой распределяется независимо от бюджетов соседних локаций.
    ///   - day: Текущий день внутри периода локации; последний день сохраняет весь доступный бюджет.
    /// - Returns: Множитель равномерного дневного лимита; вес каждой даты обратно пропорционален числу локаций поездки в этот день.
    private static func dailyBudgetMultiplier(for location: Location, on day: PlainDate) -> Double {
        guard day >= location.startPlainDate, day < location.endPlainDate,
              let trip = location.trip, !trip.isDeleted else { return 1 }

        let endDay = location.endPlainDate
        let overlappingRanges = (trip.locations ?? []).compactMap { other -> ClosedRange<PlainDate>? in
            guard other !== location, !other.isDeleted, other.trip === trip else { return nil }
            let start = max(day, other.startPlainDate)
            let end = min(endDay, other.endPlainDate)
            return start <= end ? start...end : nil
        }
        guard !overlappingRanges.isEmpty else { return 1 }

        let remainingDays = endDay.days(from: day) + 1
        var todayWeight = 1.0
        var totalWeight = 0.0

        for offset in 0..<remainingDays {
            let date = day.adding(days: offset)
            let locationsCount = overlappingRanges.reduce(1) { count, range in
                count + (range.contains(date) ? 1 : 0)
            }
            let weight = 1 / Double(locationsCount)
            totalWeight += weight
            if offset == 0 {
                todayWeight = weight
            }
        }

        return todayWeight * Double(remainingDays) / totalWeight
    }
}

/// Согласованные данные сводки, списка и быстрых подкатегорий одного дня.
struct TodaySummary {
    // MARK: - Свойства

    let data: EventSummaryData
    let expenses: [Expense]
    let quickExpenseSubcategories: [ExpenseSubcategory]
}
