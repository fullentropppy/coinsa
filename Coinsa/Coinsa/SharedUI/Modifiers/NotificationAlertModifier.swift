//
//  NotificationAlertModifier.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 18.04.2026.
//

import SwiftUI

/// Модификатор для отображения информационного алерта (только с кнопкой "OK") с поддержкой тактильного отклика.
struct NotificationAlertModifier: ViewModifier {
    // MARK: - Окружение
    
    @Environment(\.haptics) private var haptics
    
    // MARK: - Свойства
    
    let isPresented: Binding<Bool>
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let hapticTypeOnAppear: HapticType?
    
    // MARK: - Инициализация
    
    /// Создает модификатор информационного алерта.
    /// - Parameters:
    ///   - isPresented: Флаг отображения алерта.
    ///   - title: Заголовок.
    ///   - message: Сообщение.
    ///   - hapticTypeOnAppear: Тактильный отклик при появлении алерта.
    init(
        isPresented: Binding<Bool>,
        title: LocalizedStringResource,
        message: LocalizedStringResource,
        hapticTypeOnAppear: HapticType? = nil
    ) {
        self.isPresented = isPresented
        self.title = title
        self.message = message
        self.hapticTypeOnAppear = hapticTypeOnAppear
    }
    
    // MARK: - Тело View
    
    /// Подключает информационное сообщение с кнопкой закрытия и необязательным откликом при появлении.
    /// - Parameter content: Исходное представление, на котором показывается сообщение.
    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: isPresented) {
                Button(.ok, role: .cancel) {}
            } message: {
                Text(message)
            }
            .onChange(of: isPresented.wrappedValue) { _, newValue in
                if newValue, let hapticType = hapticTypeOnAppear {
                    haptics.trigger(hapticType)
                }
            }
    }
}
