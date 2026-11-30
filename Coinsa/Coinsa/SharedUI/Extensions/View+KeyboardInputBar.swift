//
//  View+KeyboardInputBar.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 12.11.2026.
//

import SwiftUI

extension View {
    // MARK: - Методы

    /// Добавляет панель очистки поля и закрытия клавиатуры; снятием фокуса управляет экран.
    /// - Parameters:
    ///   - isPresented: Показывать общую панель действий активного поля.
    ///   - onDismiss: Завершение ввода со снятием фокуса на вызывающем экране.
    func keyboardInputBar(isPresented: Bool, onDismiss: @escaping () -> Void) -> some View {
        self.modifier(
            KeyboardInputBarModifier(isPresented: isPresented, onDismiss: onDismiss)
        )
    }

    /// Подключает очистку текста активного поля к общей панели ввода.
    /// - Parameter text: Привязка к тексту поля, который очищается действием панели.
    func keyboardClearAction(text: Binding<String>) -> some View {
        self.focusedValue(
            \.keyboardClearAction,
            KeyboardClearAction(isEmpty: text.wrappedValue.isEmpty) {
                text.wrappedValue = ""
            }
        )
    }
}
