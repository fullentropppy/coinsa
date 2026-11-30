//
//  CurrentLocationProvider.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 23.08.2026.
//

import CoreLocation
import Foundation

/// Запрашивает текущую геопозицию пользователя один раз.
@MainActor
final class CurrentLocationProvider: NSObject {
    // MARK: - Состояние

    private let manager = CLLocationManager()
    private var continuations: [UUID: CheckedContinuation<CLLocation, Error>] = [:]

    // MARK: - Инициализация

    /// Создает провайдер геопозиции с точностью до сотни метров и настраивает делегат.
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
    }

    // MARK: - Операции

    /// Ожидает разовую геопозицию, объединяя параллельные запросы; отмена завершает ожидание только своего вызова.
    func requestCurrentLocation() async throws -> CLLocation {
        let requestID = UUID()

        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return
                }

                let shouldStartRequest = continuations.isEmpty
                continuations[requestID] = continuation
                if shouldStartRequest {
                    requestAuthorizationOrLocation()
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.continuations.removeValue(forKey: requestID)?.resume(throwing: CancellationError())
            }
        }
    }

    /// Продолжает общий запрос согласно разрешению геопозиции, завершая ожидающие вызовы ошибкой при отказе доступа.
    private func requestAuthorizationOrLocation() {
        if continuations.isEmpty {
            return
        }
        
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            resume(throwing: CLError(.denied))
        @unknown default:
            resume(throwing: CLError(.locationUnknown))
        }
    }

    private func resume(returning location: CLLocation) {
        let pending = continuations.values
        continuations.removeAll()
        for continuation in pending {
            continuation.resume(returning: location)
        }
    }

    private func resume(throwing error: Error) {
        let pending = continuations.values
        continuations.removeAll()
        for continuation in pending {
            continuation.resume(throwing: error)
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension CurrentLocationProvider: CLLocationManagerDelegate {
    /// Продолжает ожидающий запрос после изменения разрешения на геопозицию на MainActor.
    /// - Parameter manager: Менеджер, сообщивший об изменении разрешения.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            requestAuthorizationOrLocation()
        }
    }

    /// Завершает ожидающие запросы последней полученной геопозицией на MainActor.
    /// - Parameters:
    ///   - manager: Менеджер, получивший геопозиции.
    ///   - locations: Полученные геопозиции в порядке обновления.
    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        if let location = locations.last {
            Task { @MainActor in
                resume(returning: location)
            }
        }
    }

    /// Завершает ожидающие запросы ошибкой определения геопозиции на MainActor.
    /// - Parameters:
    ///   - manager: Менеджер, сообщивший об ошибке.
    ///   - error: Причина отказа определения геопозиции.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            resume(throwing: error)
        }
    }
}
