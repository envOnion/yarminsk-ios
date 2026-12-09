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
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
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
    var hasMissing: Bool { entries.contains { products[$0.id] == nil } }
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
