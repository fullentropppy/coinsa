//
//  AppUpdateConfig.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 21.11.2026.
//

import Foundation

/// Параметры получения сведений об обновлении приложения.
enum AppUpdateConfig {
    // MARK: - Константы

    /// Публичный JSON общего канала production и TestFlight в окружении текущей сборки.
    static let endpoint: URL = {
#if DEBUG
        URL(string: "https://api.dev.coinsa.fpppy.com/ios/testflight.json")!
#else
        URL(string: "https://api.coinsa.fpppy.com/ios/testflight.json")!
#endif
    }()
    /// Минимальный интервал между проверками в секундах.
    static let checkInterval: TimeInterval = 6 * 60 * 60
    /// Максимальное время ожидания ответа API в секундах.
    static let requestTimeout: TimeInterval = 15
}
