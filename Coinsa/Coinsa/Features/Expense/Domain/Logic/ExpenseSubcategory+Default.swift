//
//  ExpenseSubcategory+Default.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 03.06.2026.
//

extension ExpenseSubcategory {
    // MARK: - Методы

    /// Возвращает подкатегорию по умолчанию для выбранной категории.
    /// - Parameter category: Категория, определяющая начальную подкатегорию.
    static func defaultValue(with category: ExpenseCategory = .miscellaneous) -> ExpenseSubcategory {
        switch category {
        case .food: .otherFood
        case .transport: .otherTransport
        case .accommodation: .otherAccommodation
        case .leisure: .otherLeisure
        case .shopping: .otherShopping
        case .medicine: .otherMedicine
        case .miscellaneous: .otherMiscellaneous
        }
    }
    
    /// Сырое значение подкатегории по умолчанию.
    /// - Parameter category: Категория, для которой требуется код подкатегории по умолчанию.
    static func defaultCode(with category: ExpenseCategory = .miscellaneous) -> String {
        defaultValue(with: category).rawValue
    }
}
