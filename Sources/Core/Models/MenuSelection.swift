import Combine
import Foundation

/// One selection per tab container. Both entry points observe the same in-memory list.
final class GuestCatalog: ObservableObject {
    let menu: VenueMenu?
    let selection: MenuSelection?

    init(menu: VenueMenu? = try? VenueMenu.load(), file: URL? = MenuSelection.localFile) {
        self.menu = menu
        selection = menu.map { MenuSelection(menu: $0, file: file) }
    }
}

/// A guest's local list. Saved labels help identify removed portions, but never set the bill.
final class MenuSelection: ObservableObject {
    static let maximumQuantity = 999

    struct Product {
        let category: MenuCategory
        let item: MenuItem
        let variant: MenuVariant
    }

    struct Entry: Identifiable, Codable, Equatable {
        let id: String
        let name: String
        let size: String
        let lastPrice: Int
        let quantity: Int
    }

    private struct Snapshot: Codable {
        let version: Int
        let entries: [Entry]
    }

    private let products: [String: Product]
    private let file: URL?
    @Published private(set) var entries: [Entry] = []
    @Published private(set) var notice: String?
    @Published private var previous: [Entry]?

    static var localFile: URL? {
        #if DEBUG
        // UI tests must never edit the guest’s saved selection.
        if ProcessInfo.processInfo.arguments.contains("-isolatedGuestSelection") {
            return FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        }
        #endif
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("guest-menu-selection.json")
    }

    init(menu: VenueMenu, file: URL? = MenuSelection.localFile) {
        self.file = file
        var index: [String: Product] = [:]
        for category in menu.categories {
            for item in category.items {
                for variant in item.variants {
                    index[variant.id] = Product(category: category, item: item, variant: variant)
                }
            }
        }
        products = index
        guard let file, FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            let saved = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: file))
            guard saved.version == 1, saved.entries.count <= 500 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var seen = Set<String>()
            entries = saved.entries.filter {
                !$0.id.isEmpty && $0.id.count <= 200 && !$0.name.isEmpty && $0.name.count <= 400
                    && $0.size.count <= 200 && (1...99_999_999).contains($0.lastPrice)
                    && (1...Self.maximumQuantity).contains($0.quantity) && seen.insert($0.id).inserted
            }
            if entries.count != saved.entries.count {
                notice = "Часть списка не удалось восстановить. Проверьте выбор."
            }
        } catch {
            notice = "Не удалось восстановить выбор. Можно собрать список заново."
        }
    }

    func product(for id: String) -> Product? { products[id] }

    func quantity(for id: String) -> Int {
        entries.first { $0.id == id }?.quantity ?? 0
    }

    var count: Int { entries.reduce(0) { $0 + $1.quantity } }
    var missingCount: Int {
        entries.reduce(0) { $0 + (products[$1.id] == nil ? $1.quantity : 0) }
    }
    var hasMissing: Bool { missingCount > 0 }
    var hasAvailable: Bool { entries.contains { products[$0.id] != nil } }

    var summaryTitle: String {
        if hasMissing { return "Проверьте выбор" }
        return count == 0 ? "Мой выбор" : "Мой выбор · " + String(count)
    }

    var missingNotice: String {
        let count = missingCount
        let unit: String
        switch (count % 100, count % 10) {
        case (11...14, _): unit = "порций"
        case (_, 1): unit = "порция"
        case (_, 2...4): unit = "порции"
        default: unit = "порций"
        }
        return "Нет в меню · " + String(count) + " " + unit
    }

    var summaryAmount: String {
        guard hasAvailable else { return missingNotice }
        let amount = "≈ " + BYN.format(totalKopecks)
        return hasMissing ? missingNotice + "\nСумма остальных " + amount : amount
    }

    var spokenSummary: String {
        let missing = hasMissing ? "Нет в меню, порций " + String(missingCount) + ". " : ""
        guard hasAvailable else { return missing }
        return missing + (hasMissing ? "Сумма доступных позиций " : "Предварительная сумма ") + BYN.format(totalKopecks)
    }
    var canUndo: Bool { previous != nil }

    var totalKopecks: Int {
        entries.reduce(0) { sum, entry in
            sum + (products[entry.id]?.variant.priceKopecks ?? 0) * entry.quantity
        }
    }

    func setQuantity(_ quantity: Int, for id: String) {
        guard (0...Self.maximumQuantity).contains(quantity) else { return }
        let index = entries.firstIndex { $0.id == id }
        if quantity == 0 {
            guard let index else { return }
            previous = entries
            entries.remove(at: index)
        } else {
            guard let product = products[id] else { return }
            let entry = Entry(id: id, name: product.item.name, size: product.variant.size,
                              lastPrice: product.variant.priceKopecks, quantity: quantity)
            previous = nil
            if let index {
                entries[index] = entry
            } else {
                entries.append(entry)
            }
        }
        save()
    }

    func clear() {
        guard !entries.isEmpty else { return }
        previous = entries
        entries = []
        save()
    }

    func undoRemoval() {
        guard let previous else { return }
        entries = previous
        self.previous = nil
        save()
    }

    private func save() {
        do {
            guard let file else { throw CocoaError(.fileNoSuchFile) }
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(Snapshot(version: 1, entries: entries))
            try data.write(to: file, options: .atomic)
            notice = nil
        } catch {
            notice = "Не удалось сохранить изменения на устройстве. После закрытия приложения список может измениться."
        }
    }
}
