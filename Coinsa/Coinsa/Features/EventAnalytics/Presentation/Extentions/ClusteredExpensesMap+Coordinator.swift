//
//  ClusteredExpensesMap+Coordinator.swift
//  Coinsa
//
//  Created by Daniil Gritsenko on 13.11.2026.
//

import MapKit
import SwiftUI

extension ClusteredExpensesMap {
    // MARK: - Внутренние типы

    final class Coordinator: NSObject, MKMapViewDelegate {
        // MARK: - Хранимые свойства

        private var parent: ClusteredExpensesMap
        private var annotationsByID: [UUID: ExpenseMapAnnotation] = [:]
        private var lastFitRequest: Int
        private var needsFit: Bool
        private var animatesFit = false

        // MARK: - Инициализация

        /// Создает координатор карты и запрашивает начальный охват, если камера еще не сохранена.
        /// - Parameter parent: Текущее SwiftUI-представление с метками, камерой и действиями карты.
        init(_ parent: ClusteredExpensesMap) {
            self.parent = parent
            lastFitRequest = parent.fitRequest
            needsFit = parent.cameraState.camera == nil
        }

        // MARK: - Обновление карты

        /// Синхронизирует метки по UUID и содержимому и обрабатывает новый запрос охвата карты.
        /// - Parameters:
        ///   - parent: Актуальные данные и действия SwiftUI-представления.
        ///   - map: Карта для обновления меток и камеры.
        func update(_ parent: ClusteredExpensesMap, on map: MKMapView) {
            self.parent = parent
            let itemsByID = Dictionary(parent.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let removed = annotationsByID.values.filter { itemsByID[$0.item.id] != $0.item }
            map.removeAnnotations(removed)
            for annotation in removed {
                annotationsByID.removeValue(forKey: annotation.item.id)
            }

            let added = itemsByID.values
                .filter { annotationsByID[$0.id] == nil }
                .map { ExpenseMapAnnotation(item: $0) }
            for annotation in added {
                annotationsByID[annotation.item.id] = annotation
            }
            map.addAnnotations(added)

            if lastFitRequest != parent.fitRequest {
                lastFitRequest = parent.fitRequest
                needsFit = true
                animatesFit = true
            }
            fitIfNeeded(on: map)
        }

        /// Выполняет отложенный охват меток, когда карта получила ненулевые размеры.
        /// - Parameter map: Карта, отступы которой учитываются при выборе видимой области.
        func fitIfNeeded(on map: MKMapView) {
            guard needsFit, map.bounds.width > 0, map.bounds.height > 0,
                  let rect = ExpenseMapViewport.visibleRect(for: parent.items.map { $0.coordinate.coreLocationCoordinate }) else {
                return
            }

            needsFit = false
            map.setVisibleMapRect(rect, edgePadding: map.layoutMargins, animated: animatesFit)
        }

        // MARK: - MKMapViewDelegate

        /// Сохраняет камеру после изменения видимой области карты.
        /// - Parameters:
        ///   - mapView: Карта с новой камерой.
        ///   - animated: Признак анимированного изменения области, переданный MapKit.
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            parent.cameraState.camera = mapView.camera.copy() as? MKMapCamera
        }

        /// Настраивает переиспользуемую метку траты или кластера; для остальных аннотаций возвращает nil.
        /// - Parameters:
        ///   - mapView: Карта, предоставляющая переиспользуемые представления меток.
        ///   - annotation: Аннотация траты или группы трат.
        func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
            if let cluster = annotation as? MKClusterAnnotation {
                guard let view = mapView.dequeueReusableAnnotationView(withIdentifier: "cluster", for: annotation) as? MKMarkerAnnotationView else {
                    return nil
                }

                view.subtitleVisibility = .hidden
                view.glyphText = String(cluster.memberAnnotations.count)

                return view
            }

            guard let expense = annotation as? ExpenseMapAnnotation,
                  let view = mapView.dequeueReusableAnnotationView(withIdentifier: "expense", for: annotation) as? MKMarkerAnnotationView else {
                return nil
            }

            view.clusteringIdentifier = "expenses"
            view.markerTintColor = UIColor(expense.item.color)
            view.glyphImage = UIImage(systemName: expense.item.icon)
            view.glyphTintColor = .systemBackground
            
            return view
        }

        /// Снимает выделение метки и передает выбор траты или группы вызывающему экрану.
        /// - Parameters:
        ///   - mapView: Карта, на которой выбрана метка.
        ///   - view: Представление выбранной аннотации.
        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation else { return }
            mapView.deselectAnnotation(annotation, animated: false)

            if let expense = annotation as? ExpenseMapAnnotation {
                parent.onSelectExpense(expense.item.id)
            } else if let cluster = annotation as? MKClusterAnnotation {
                let expenseIDs = cluster.memberAnnotations.compactMap { ($0 as? ExpenseMapAnnotation)?.item.id }
                parent.onSelectGroup(expenseIDs)
            }
        }
    }
}
