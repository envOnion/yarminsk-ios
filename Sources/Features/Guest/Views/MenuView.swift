import SwiftUI

public struct MenuView: View {
    @StateObject private var catalog: GuestCatalog

    public init() {
        _catalog = StateObject(wrappedValue: GuestCatalog())
    }

    init(catalog: GuestCatalog) {
        _catalog = StateObject(wrappedValue: catalog)
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let menu = catalog.menu, let selection = catalog.selection {
                    MenuBrowser(menu: menu, selection: selection)
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            Text("Не удалось открыть меню").font(.title2)
                            Text("Уточните блюда и цены у хостеса.")
                            Link(destination: VenueDetails.phoneURL) {
                                Label(VenueDetails.phone, systemImage: "phone.fill").frame(minHeight: 44)
                            }
                        }.padding(24)
                    }
                }
            }
            .foregroundColor(.guestText)
            .background(Color.guestBackground)
            .tint(.guestAccent)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct MenuBrowser: View {
    let menu: VenueMenu
    @ObservedObject var selection: MenuSelection

    @State private var service: MenuService = .main
    @State private var categoryID: String?
    @State private var query = ""
    @FocusState private var editing: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSize

    private var compactFilters: Bool { verticalSize == .compact || typeSize.isAccessibilitySize }
    private var searching: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var selected: MenuCategory? { menu.categories.first { $0.id == categoryID } }

    var body: some View {
        let categories = menu.filtered(query: query, categoryID: categoryID, browsing: service)
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                if !searching && !editing && !compactFilters {
                    servicePicker
                }
                searchField
                categoryPicker
            }
            .padding(.horizontal, 16).padding(.top, 8)
            Divider().overlay(Color.guestLine)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    if searching && !categories.isEmpty {
                        let count = categories.reduce(0) { $0 + $1.items.count }
                        Text("Найдено позиций — \(count)")
                            .font(.subheadline.weight(.medium)).foregroundColor(.guestText)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if !searching {
                        VStack(alignment: .leading, spacing: 4) {
                            updateDate
                            if selection.entries.isEmpty {
                                Text("Нажмите «+», чтобы собрать свой список.")
                                    .font(.footnote).foregroundColor(.guestMuted)
                            }
                        }
                    }
                    if categories.isEmpty { emptyResults }
                    ForEach(categories) { category in
                        MenuGroupView(category: category, selection: selection)
                    }
                    if searching { updateDate }
                    Text("Наличие блюд и состав уточняйте у хостеса.")
                        .font(.footnote).foregroundColor(.guestMuted)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .id([service.rawValue, categoryID ?? "", query])
        }
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !editing { SelectionBar(selection: selection) }
        }
        .onChange(of: selection.count) { _ in editing = false }
        .navigationDestination(for: String.self) { id in
            if let group = menu.categories.first(where: { $0.items.contains { $0.id == id } }),
               let item = group.items.first(where: { $0.id == id }) {
                DishView(item: item, category: group, selection: selection)
                    .safeAreaInset(edge: .bottom, spacing: 0) { SelectionBar(selection: selection) }
            }
        }
    }

    private var updateDate: some View {
        Text("Меню обновлено " + menu.displayDate)
            .font(.footnote).foregroundColor(.guestMuted)
    }

    private func select(_ value: MenuService) {
        service = value
        categoryID = nil
        query = ""
        editing = false
    }

    private var servicePicker: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { serviceButtons }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) { serviceButtons }
            }
        }
        .padding(3)
        .guestPanel(.guestSurface, radius: 15)
    }

    @ViewBuilder private var serviceButtons: some View {
        ForEach(MenuService.allCases, id: \.self) { value in
            Button { select(value) } label: {
                Text(value.title).font(.subheadline.weight(service == value ? .bold : .medium))
                    .fixedSize().padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundColor(service == value ? .white : .guestDescription)
                    .guestPanel(service == value ? .guestActive : .clear,
                                border: service == value ? .guestOutline : .clear, radius: 12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(service == value ? .isSelected : [])
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundColor(.guestMuted).accessibilityHidden(true)
            TextField("Поиск", text: $query, prompt: Text(typeSize.isAccessibilitySize ? "Поиск" : "Блюдо или ингредиент").foregroundColor(.guestMuted))
                .textFieldStyle(.plain)
                .font(.body).frame(minHeight: 44).focused($editing).submitLabel(.search)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .accessibilityLabel(categoryID == nil ? "Поиск по всему меню" : "Поиск в выбранном разделе")
                .accessibilityIdentifier("menu.search")
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(minWidth: 44, minHeight: 44)
                }.accessibilityLabel("Очистить поиск")
            }
            if editing {
                Button { editing = false } label: {
                    Image(systemName: "keyboard.chevron.compact.down").frame(minWidth: 44, minHeight: 44)
                }.accessibilityLabel("Скрыть клавиатуру")
            }
        }
        .padding(.leading, 14).padding(.trailing, 6)
        .frame(minHeight: 48)
        .guestPanel(.guestSurface, border: editing ? .guestAccent : .guestOutline, radius: 14)
    }

    private var scopeTitle: String {
        if let selected { return selected.title }
        if searching || editing { return "По всему меню" }
        return compactFilters ? "Разделы · " + service.title : "Все разделы"
    }

    private var categoryPicker: some View {
        HStack(spacing: 8) {
            Menu {
                if compactFilters || searching || editing {
                    Section("Открыть меню") {
                        ForEach(MenuService.allCases, id: \.self) { value in
                            Button(value.title) { select(value) }
                        }
                    }
                }
                Button("Все разделы") { categoryID = nil }
                ForEach(MenuService.allCases, id: \.self) { value in
                    Section(value.title) {
                        ForEach(menu.categories.filter { $0.service == value }) { group in
                            Button {
                                service = value
                                categoryID = group.id
                                editing = false
                            } label: {
                                if categoryID == group.id {
                                    Label(group.title, systemImage: "checkmark")
                                } else {
                                    Text(group.title)
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease")
                    Text(scopeTitle)
                        .multilineTextAlignment(.leading)
                    Image(systemName: "chevron.down").font(.caption)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .frame(minHeight: 44)
            .accessibilityHint("Выбрать раздел меню")
            .accessibilityIdentifier("menu.sections")
            if categoryID != nil {
                Button { categoryID = nil } label: {
                    if typeSize.isAccessibilitySize {
                        Image(systemName: "xmark.circle").frame(minWidth: 44, minHeight: 44)
                    } else {
                        Text("Сбросить").frame(minWidth: 44, minHeight: 44)
                    }
                }
                .accessibilityLabel("Сбросить фильтр раздела")
                .accessibilityIdentifier("menu.resetFilter")
            }
        }
        .font(.subheadline.weight(.medium)).foregroundColor(.guestAccent)
    }

    private var emptyResults: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "magnifyingglass").font(.title).foregroundColor(.guestAccent).accessibilityHidden(true)
            Text("Ничего не найдено").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("Проверьте название или попробуйте другой ингредиент.")
            Button {
                if categoryID != nil { categoryID = nil } else { query = "" }
                editing = false
            } label: {
                Text(categoryID == nil ? "Очистить поиск" : "Искать по всему меню").frame(minHeight: 44)
            }
        }
    }
}

struct MenuGroupView: View {
    let category: MenuCategory
    let selection: MenuSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(category.title.uppercased()).font(.yarSection).foregroundColor(.guestText).accessibilityAddTraits(.isHeader)
            if let hours = category.note {
                Label(hours, systemImage: "clock").font(.subheadline).foregroundColor(.guestMuted)
            }
            ForEach(category.items) { item in
                DishRow(item: item, selection: selection)
            }
        }
    }
}

struct DishRow: View {
    let item: MenuItem
    let selection: MenuSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink(value: item.id) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(item.name).font(.headline).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.guestMuted)
                            .accessibilityHidden(true)
                    }
                    if !item.description.isEmpty {
                        Text(item.description).font(.subheadline).lineSpacing(2).multilineTextAlignment(.leading).foregroundColor(.guestDescription)
                    }
                }
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Открыть карточку")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("menu.item." + item.id)
            VariantList(item: item, selection: selection)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .guestPanel(.guestSurface, radius: 17)
        .foregroundColor(.guestText)
    }
}

private struct VariantList: View {
    let item: MenuItem
    let selection: MenuSelection

    var body: some View {
        ForEach(item.variants) { variant in
            SelectablePortion(item: item, variant: variant, selection: selection)
        }
    }
}

struct DishView: View {
    let item: MenuItem
    let category: MenuCategory
    let selection: MenuSelection

    var body: some View {
        ScrollView {
            DishContent(item: item, category: category, selection: selection)
        }
        .background(Color.guestBackground)
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

struct DishContent: View {
    let item: MenuItem
    let category: MenuCategory
    let selection: MenuSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(item.name).font(.title.bold()).accessibilityAddTraits(.isHeader)
            if let hours = category.note {
                Label(hours, systemImage: "clock").foregroundColor(.guestMuted)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text(item.variants.count > 1 ? "Выберите порцию" : "Порция")
                    .font(.subheadline.weight(.semibold)).foregroundColor(.guestMuted)
                VariantList(item: item, selection: selection)
            }
            .padding(16).guestPanel(.guestSurface, radius: 17)
            if item.variants.allSatisfy({ $0.size.isEmpty }) {
                Text("Размер порции не указан.").foregroundColor(.guestMuted)
            }
            if !item.details.isEmpty {
                Text("СОСТАВ").font(.yarSection).foregroundColor(.guestAccent).accessibilityAddTraits(.isHeader)
                Text(item.details).font(.body).lineSpacing(4).textSelection(.enabled)
                if !item.description.isEmpty && item.description != item.details {
                    DisclosureGroup {
                        Text(item.description).font(.body).lineSpacing(3)
                            .foregroundColor(.guestDescription).textSelection(.enabled)
                    } label: {
                        Text("Краткое описание").frame(minHeight: 44)
                    }
                }
            } else if !item.description.isEmpty {
                Text(item.description).font(.body).lineSpacing(3)
                    .foregroundColor(.guestDescription).textSelection(.enabled)
            } else {
                Text("Состав в меню не указан.").foregroundColor(.guestMuted)
            }
            Divider().overlay(Color.guestLine)
            Text("Если у вас есть аллергия, уточните состав у хостеса.")
                .font(.callout).foregroundColor(.guestMuted)
            Link(destination: VenueDetails.phoneURL) {
                Label("Позвонить", systemImage: "phone").font(.headline).frame(minHeight: 44)
            }.foregroundColor(.guestAccent)
        }
        .foregroundColor(.guestText)
        .padding(20).frame(maxWidth: 650, alignment: .leading).frame(maxWidth: .infinity)
    }
}
