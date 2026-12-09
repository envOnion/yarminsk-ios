import SwiftUI

/// The button belongs to one exact portion, including when a dish has multiple prices.
struct SelectablePortion: View {
    let item: MenuItem
    let variant: MenuVariant
    @ObservedObject var selection: MenuSelection

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                size.fixedSize()
                Spacer(minLength: 0)
                price.fixedSize()
                controls.fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                size
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        price.fixedSize()
                        Spacer(minLength: 0)
                        controls.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        price
                        controls
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var size: some View {
        if !variant.size.isEmpty {
            Text(variant.size).font(.body).foregroundColor(.guestMuted)
        }
    }

    private var price: some View {
        Text(variant.formattedPrice).font(.headline.monospacedDigit()).foregroundColor(.guestText)
            .accessibilityLabel(variant.spokenPrice)
    }

    private var controls: some View {
        QuantityButtons(name: item.name, variant: variant, selection: selection)
    }
}

private struct QuantityButtons: View {
    let name: String
    let variant: MenuVariant
    @ObservedObject var selection: MenuSelection

    private var quantity: Int { selection.quantity(for: variant.id) }
    private var label: String { [name, variant.size].filter { !$0.isEmpty }.joined(separator: ", ") }

    var body: some View {
        HStack(spacing: 2) {
            if quantity > 0 {
                Button { selection.setQuantity(quantity - 1, for: variant.id) } label: {
                    Image(systemName: "minus").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityLabel((quantity == 1 ? "Убрать из выбора, " : "Уменьшить количество, ") + label)
                .accessibilityIdentifier("choice.minus." + variant.id)
                Text(String(quantity)).monospacedDigit().fixedSize()
                    .frame(minWidth: 22)
                    .accessibilityLabel("Количество, \(quantity)")
            }
            Button { selection.setQuantity(quantity + 1, for: variant.id) } label: {
                Image(systemName: "plus").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .disabled(quantity >= MenuSelection.maximumQuantity)
            .accessibilityLabel((quantity == 0 ? "Добавить в мой выбор, " : "Увеличить количество, ") + label)
            .accessibilityValue("\(quantity), " + variant.spokenPrice + " за порцию")
            .accessibilityIdentifier("choice.plus." + variant.id)
        }
        .font(.headline)
        .buttonStyle(.plain)
        .foregroundColor(quantity == 0 ? .guestAccent : .guestText)
        .guestPanel(quantity == 0 ? .guestRaised : .guestActive, border: .guestOutline, radius: 16)
    }
}

private struct OpenGuestCardKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var openGuestCard: (() -> Void)? {
        get { self[OpenGuestCardKey.self] }
        set { self[OpenGuestCardKey.self] = newValue }
    }
}

struct SelectionBar: View {
    @ObservedObject var selection: MenuSelection
    var onHome = false
    @Environment(\.openGuestCard) private var openGuestCard
    @State private var showingList = false
    @State private var pendingCard = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hasContent: Bool { !selection.entries.isEmpty || selection.canUndo || selection.notice != nil }

    var body: some View {
        // Keep the presentation host alive when the last portion is removed inside the sheet.
        VStack(spacing: 6) {
            if !showingList { SelectionFeedback(selection: selection) }
            if !selection.entries.isEmpty {
                Button { showingList = true } label: {
                    HStack(spacing: 10) {
                        if typeSize.isAccessibilitySize && !onHome {
                            Image(systemName: selection.hasMissing ? "exclamationmark.triangle" : "list.bullet")
                            Text(selection.hasMissing ? selection.missingNotice : String(selection.count))
                            Spacer()
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    title.fixedSize()
                                    Spacer(minLength: 0)
                                    amount.fixedSize()
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    title
                                    amount.padding(.leading, GuestLayout.leadingIcon + 12)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Image(systemName: "chevron.right").frame(width: GuestLayout.trailingIcon).font(.footnote)
                    }
                    .font(.headline).foregroundColor(.guestText)
                    .padding(.horizontal, GuestLayout.panelInset).padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .guestPanel(onHome ? .guestSurface : .guestActive, border: .guestOutline, radius: 15)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(selection.hasMissing ? "Проверьте выбор" : "Мой выбор, порций " + String(selection.count))
                .accessibilityValue(selection.spokenSummary)
                .accessibilityHint("Открыть список, чтобы показать сотруднику")
                .accessibilityIdentifier("choice.open")
            }
        }
        .padding(.top, onHome && hasContent ? 12 : 0)
        .guestColumn(inset: !onHome)
        .padding(.vertical, !onHome && hasContent ? 8 : 0)
        .frame(maxWidth: .infinity)
        .background(Color.guestBackground)
        .sheet(isPresented: $showingList, onDismiss: {
            guard pendingCard else { return }
            pendingCard = false
            openGuestCard?()
        }) {
            SelectionSheet(selection: selection)
                .environment(\.openGuestCard, openGuestCard == nil ? nil : {
                    pendingCard = true
                    showingList = false
                })
        }
    }

    private var title: some View {
        HStack(spacing: 12) {
            Image(systemName: selection.hasMissing ? "exclamationmark.triangle" : "list.bullet")
                .frame(width: GuestLayout.leadingIcon)
            Text(selection.summaryTitle)
        }
    }

    private var amount: some View {
        Text(selection.summaryAmount).monospacedDigit().multilineTextAlignment(.leading)
    }
}

private struct SelectionFeedback: View {
    @ObservedObject var selection: MenuSelection

    var body: some View {
        if let notice = selection.notice {
            Text(notice).font(.footnote).foregroundColor(.guestText)
        }
        if selection.canUndo {
            Button { selection.undoRemoval() } label: {
                Label("Отменить удаление", systemImage: "arrow.uturn.backward")
                    .font(.callout).frame(minHeight: 44)
            }
            .foregroundColor(.guestAccent)
            .accessibilityIdentifier("choice.undo")
        }
    }
}

private struct SelectionSheet: View {
    @ObservedObject var selection: MenuSelection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SelectionList(selection: selection)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Готово") { dismiss() }
                    }
                }
        }
        .tint(.guestAccent)
    }
}

struct SelectionList: View {
    @Environment(\.openGuestCard) private var openGuestCard
    @ObservedObject var selection: MenuSelection
    @State private var confirmingClear = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("МОЙ ВЫБОР").font(.yarGuestTitle).accessibilityAddTraits(.isHeader)
                if selection.entries.isEmpty {
                    Text("Пока ничего не выбрано").font(.title2.bold())
                    Text("Нажмите «+» рядом с нужной порцией в меню. Здесь появятся блюда и предварительная сумма.")
                        .foregroundColor(.guestDescription)
                } else {
                    Text("Список хранится на этом устройстве. Для заказа покажите его официанту.")
                        .foregroundColor(.guestDescription)
                    Divider().overlay(Color.guestLine)
                    ForEach(selection.entries) { entry in
                        SelectionRow(entry: entry, selection: selection)
                        Divider().overlay(Color.guestLine)
                    }
                    Button { confirmingClear = true } label: {
                        Label("Очистить список", systemImage: "trash").frame(minHeight: 44).foregroundColor(.guestMuted)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.guestAccent)
                    .accessibilityIdentifier("choice.clear")
                }
                if typeSize.isAccessibilitySize { summary }
            }
            .padding(.vertical, 20).guestColumn()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                summary.guestColumn().padding(.vertical, 8)
                    .frame(maxWidth: .infinity).background(Color.guestBackground)
            }
        }
        .foregroundColor(.guestText)
        .background(Color.guestBackground)
        .confirmationDialog("Очистить весь список?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Очистить список", role: .destructive) { selection.clear() }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            SelectionFeedback(selection: selection)
            if !selection.entries.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    if selection.hasMissing {
                        Label(selection.missingNotice, systemImage: "exclamationmark.triangle")
                            .font(.headline).foregroundColor(.guestAccent)
                    }
                    if selection.hasAvailable {
                        Text(selection.hasMissing ? "Сумма доступных позиций" : "Предварительная сумма")
                            .font(.subheadline).foregroundColor(.guestDescription)
                        Text(BYN.format(selection.totalKopecks)).font(.title.bold().monospacedDigit())
                            .accessibilityIdentifier("choice.total")
                        Text("Скидку и итог уточните у официанта.").font(.footnote).foregroundColor(.guestMuted)
                    } else {
                        Text("Выберите другие блюда в меню.").foregroundColor(.guestDescription)
                    }
                    if let openGuestCard {
                        Button(action: openGuestCard) {
                            Label("Открыть мою карту", systemImage: "qrcode")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).foregroundColor(.guestAccent)
                        .accessibilityIdentifier("choice.openCard")
                    }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).yarPassSurface()
            }
        }
    }
}

private struct SelectionRow: View {
    let entry: MenuSelection.Entry
    @ObservedObject var selection: MenuSelection

    var body: some View {
        let product = selection.product(for: entry.id)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if let product {
                    NavigationLink {
                        DishView(item: product.item, category: product.category, selection: selection)
                    } label: {
                        Text(product.item.name).font(.headline).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Открыть карточку")
                } else {
                    Text(entry.name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button { selection.setQuantity(0, for: entry.id) } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.guestMuted)
                .accessibilityLabel("Удалить, " + entry.name + ", " + entry.size)
                .accessibilityIdentifier("choice.remove." + entry.id)
            }
            if let product {
                if !product.variant.size.isEmpty {
                    Text(product.variant.size).foregroundColor(.guestDescription)
                }
                if let hours = product.category.note {
                    Text(hours).font(.footnote).foregroundColor(.guestMuted)
                }
                if entry.name != product.item.name {
                    Text("Раньше в меню — " + entry.name).foregroundColor(.guestAccent)
                }
                if entry.lastPrice != product.variant.priceKopecks {
                    Text("Цена изменилась с " + BYN.format(entry.lastPrice) + " до " + product.variant.formattedPrice)
                        .foregroundColor(.guestAccent)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        controls(product).fixedSize()
                        Spacer(minLength: 0)
                        costs(product).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        controls(product)
                        costs(product)
                    }
                }
            } else {
                Text([entry.size, "Количество — \(entry.quantity)"].filter { !$0.isEmpty }.joined(separator: " · "))
                Text("Этой порции больше нет в меню. Выберите другую.").foregroundColor(.guestAccent)
            }
        }
    }

    private func controls(_ product: MenuSelection.Product) -> some View {
        QuantityButtons(name: product.item.name, variant: product.variant, selection: selection)
    }

    private func costs(_ product: MenuSelection.Product) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text(BYN.format(product.variant.priceKopecks * entry.quantity)).font(.headline.monospacedDigit())
            if entry.quantity > 1 {
                Text(product.variant.formattedPrice + " за порцию").font(.footnote).foregroundColor(.guestMuted)
            }
        }
    }
}
