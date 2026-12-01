//
//  ToolbarButton.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 08.03.2026.
//

import SwiftUI

/// Кнопка для использования в панелях инструментов.
struct ToolbarButton: View {
    // MARK: - Окружение
    
    @Environment(\.haptics) private var haptics
    
    // MARK: - Свойства
    
    private let title: LocalizedStringResource?
    private let icon: String
    private let action: () -> Void
    private let hapticType: HapticType?
    
    // MARK: - Инициализация
    
    /// Создает кнопку панели инструментов с иконкой, действием и необязательным тактильным откликом.
    /// - Parameters:
    ///   - title: Необязательный заголовок кнопки.
    ///   - icon: Название системной иконки.
    ///   - action: Действие при нажатии кнопки.
    ///   - hapticType: Необязательный тип тактильного отклика при нажатии.
    private init(
        title: LocalizedStringResource? = nil,
        icon: String,
        action: @escaping () -> Void,
        hapticType: HapticType? = nil
    ) {
        self.title = title
        self.icon = icon
        self.action = action
        self.hapticType = hapticType
    }
    
    // MARK: - Тело View
    
    var body: some View {
        Button {
            if let hapticType {
                haptics.trigger(hapticType)
            }
            action()
        } label: {
            if let title {
                Label(title, systemImage: icon)
            } else {
                Image(systemName: icon)
            }
        }
    }
}

// MARK: - Предопределенные варианты

extension ToolbarButton {
    /// Кнопка "ОК" (галочка) с тактильным откликом `.tap`.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func ok(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .ok : nil
        return ToolbarButton(title: title, icon: AppSymbols.checkmark, action: action, hapticType: .tap)
    }
    
    /// Кнопка добавления (плюс) с тактильным откликом `.add`.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func add(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .add : nil
        return ToolbarButton(title: title, icon: AppSymbols.plus, action: action, hapticType: .add)
    }
    
    /// Кнопка редактирования (карандаш) с тактильным откликом `.tap`.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func edit(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .edit : nil
        return ToolbarButton(title: title, icon: AppSymbols.pencil, action: action, hapticType: .tap)
    }
    
    /// Кнопка удаления (корзина) с тактильным откликом `.warning`.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func delete(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .delete : nil
        return ToolbarButton(title: title, icon: AppSymbols.trash, action: action, hapticType: .warning)
    }
    
    /// Кнопка закрытия (крестик) без тактильного отклика.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func close(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .close : nil
        return ToolbarButton(title: title, icon: AppSymbols.xmark, action: action)
    }
        
    /// Кнопка настроек (шестеренка) без тактильного отклика.
    /// - Parameters:
    ///   - showsTitle: Показывать текст действия рядом с иконкой.
    ///   - action: Действие при нажатии кнопки.
    static func settings(showsTitle: Bool = false, action: @escaping () -> Void) -> some View {
        let title: LocalizedStringResource? = showsTitle ? .settings : nil
        return ToolbarButton(title: title, icon: AppSymbols.gear, action: action)
    }
}

// MARK: - Превью

#Preview("Icons Only") {
    VStack(spacing: 20) {
        ToolbarButton.ok {}
        ToolbarButton.add {}
        ToolbarButton.edit {}
        ToolbarButton.delete {}
        ToolbarButton.close {}
        ToolbarButton.settings {}
    }
}

#Preview("With Titles") {
    VStack(alignment: .leading, spacing: 20) {
        ToolbarButton.ok(showsTitle: true) {}
        ToolbarButton.add(showsTitle: true) {}
        ToolbarButton.edit(showsTitle: true) {}
        ToolbarButton.delete(showsTitle: true) {}
        ToolbarButton.close(showsTitle: true) {}
        ToolbarButton.settings(showsTitle: true) {}
    }
    .padding()
}
