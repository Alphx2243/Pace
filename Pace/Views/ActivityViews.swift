import SwiftUI

struct TransactionRow: View {
    let transaction: Transaction; let currency: String
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: transaction.category.symbol).font(.title3).frame(width: 43, height: 43).background(PaceStyle.sage.opacity(0.23), in: Circle())
            VStack(alignment: .leading, spacing: 3) { Text(transaction.title).font(.headline); Text("\(transaction.category.title) · \(transaction.date.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary) }
            Spacer(minLength: 8)
            MoneyText(value: transaction.type == .income ? transaction.amount : -transaction.amount, currency: currency, size: 16)
        }.padding(.vertical, 9).accessibilityElement(children: .combine)
    }
}

struct TransactionsView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var search = ""
    @State private var type = "All"
    @State private var category = "All"
    @State private var selected: Transaction?
    @State private var adding = false
    private var filtered: [Transaction] {
        store.engine.filteredTransactions(store.transactions, search: search, type: EntryType(rawValue: type), category: Category(rawValue: category))
    }
    var body: some View {
        NavigationStack {
            PacePage {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Activity").font(.system(size: 42, design: .serif)).padding(.top, 24)
                    TextField("Search activity", text: $search).textFieldStyle(.roundedBorder).accessibilityIdentifier("searchTransactions")
                    HStack {
                        Picker("Type", selection: $type) { ForEach(["All", "expense", "income"], id: \.self) { Text($0.capitalized) } }.pickerStyle(.menu)
                        Picker("Category", selection: $category) { Text("All").tag("All"); ForEach(Category.allCases) { Text($0.title).tag($0.rawValue) } }.pickerStyle(.menu)
                        Spacer()
                        Button { adding = true } label: { Image(systemName: "plus").font(.headline).frame(width: 42, height: 42).background(PaceStyle.lime, in: Circle()) }.accessibilityIdentifier("addTransaction")
                    }
                    if filtered.isEmpty { ContentUnavailableView("Nothing here yet", systemImage: "tray", description: Text("Add a transaction or change your filters.")) }
                    ForEach(filtered) { transaction in
                        Button { selected = transaction } label: { TransactionRow(transaction: transaction, currency: store.profile?.currency ?? "INR") }.buttonStyle(.plain)
                        Rectangle().fill(PaceStyle.sage.opacity(0.3)).frame(height: 1)
                    }
                }
            }.navigationBarHidden(true)
                .sheet(isPresented: $adding) { TransactionEditor() }
                .sheet(item: $selected) { TransactionEditor(existing: $0) }
        }
    }
}

struct TransactionEditor: View {
    @EnvironmentObject private var store: PaceStore
    @Environment(\.dismiss) private var dismiss
    var existing: Transaction?
    @State private var title = ""
    @State private var amount = ""
    @State private var type: EntryType = .expense
    @State private var category: Category = .food
    @State private var date = Date()
    @State private var note = ""
    @State private var confirmDelete = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Entry") {
                    TextField("Title", text: $title).accessibilityIdentifier("transactionTitle")
                    TextField("Amount", text: $amount).keyboardType(.decimalPad).accessibilityIdentifier("transactionAmount")
                    Picker("Type", selection: $type) { ForEach(EntryType.allCases) { Text($0.rawValue.capitalized).tag($0) } }
                    Picker("Category", selection: $category) { ForEach(Category.options(for: type)) { Text($0.title).tag($0) } }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note (optional)", text: $note)
                }
                if existing != nil { Button("Delete transaction", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("deleteTransaction") }
            }.navigationTitle(existing == nil ? "New transaction" : "Edit transaction")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || (Decimal(string: amount) ?? 0) <= 0).accessibilityIdentifier("saveTransaction") } }
                .confirmationDialog("Delete this transaction?", isPresented: $confirmDelete) { Button("Delete", role: .destructive) { if let existing { store.delete(existing) }; dismiss() } }
                .onAppear { if let existing { title = existing.title; amount = "\(existing.amount)"; type = existing.type; category = existing.category; date = existing.date; note = existing.note } }
                .onChange(of: type) { _, newType in if !Category.options(for: newType).contains(category) { category = Category.options(for: newType)[0] } }
        }
    }
    private func save() {
        guard let amount = Decimal(string: amount), amount > 0 else { return }
        store.save(Transaction(id: existing?.id ?? UUID(), title: title.trimmingCharacters(in: .whitespaces), amount: amount, type: type, category: category, date: date, note: note))
        dismiss()
    }
}

struct CommitmentsView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var adding = false
    @State private var selected: Commitment?
    var body: some View {
        PacePage {
            VStack(alignment: .leading, spacing: 20) {
                Text("Commitments").font(.system(size: 38, design: .serif)).padding(.top, 24)
                Text("Only unpaid occurrences count toward your pace.").foregroundStyle(.secondary)
                Button("Add commitment") { adding = true }.buttonStyle(PaceButtonStyle()).accessibilityIdentifier("addCommitment")
                ForEach(store.commitments) { commitment in
                    VStack(alignment: .leading, spacing: 8) {
                        Button { selected = commitment } label: {
                            HStack { VStack(alignment: .leading) { Text(commitment.title).font(.headline); Text("\(commitment.recurrence.title) · \(commitment.dueDate.formatted(date: .abbreviated, time: .omitted))").font(.caption) }; Spacer(); MoneyText(value: commitment.amount, currency: store.profile?.currency ?? "INR", size: 18) }
                        }.buttonStyle(.plain)
                        HStack { Text(commitment.isActive ? "Active" : "Inactive").font(.caption); Spacer(); if let occurrence = store.result?.occurrences.first(where: { $0.commitment.id == commitment.id }) { Button("Mark paid") { store.pay(commitment, on: occurrence.date) }.font(.caption.bold()) } }
                    }.padding(.vertical, 10)
                    Divider()
                }
            }
        }.sheet(isPresented: $adding) { CommitmentEditor() }.sheet(item: $selected) { CommitmentEditor(existing: $0) }
    }
}

struct CommitmentEditor: View {
    @EnvironmentObject private var store: PaceStore
    @Environment(\.dismiss) private var dismiss
    var existing: Commitment?
    @State private var title = ""
    @State private var amount = ""
    @State private var dueDate = Date()
    @State private var recurrence: Recurrence = .monthly
    @State private var active = true
    @State private var confirmDelete = false
    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $title).accessibilityIdentifier("commitmentTitle")
                TextField("Amount", text: $amount).keyboardType(.decimalPad).accessibilityIdentifier("commitmentAmount")
                DatePicker("Due date", selection: $dueDate, displayedComponents: .date)
                Picker("Repeats", selection: $recurrence) { ForEach(Recurrence.allCases) { Text($0.title).tag($0) } }
                Toggle("Active", isOn: $active)
                if existing != nil { Button("Delete commitment", role: .destructive) { confirmDelete = true } }
            }.navigationTitle(existing == nil ? "New commitment" : "Edit commitment")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(title.isEmpty || (Decimal(string: amount) ?? 0) <= 0).accessibilityIdentifier("saveCommitment") } }
                .confirmationDialog("Delete this commitment?", isPresented: $confirmDelete) { Button("Delete", role: .destructive) { if let existing { store.delete(existing) }; dismiss() } }
                .onAppear { if let existing { title = existing.title; amount = "\(existing.amount)"; dueDate = existing.dueDate; recurrence = existing.recurrence; active = existing.isActive } }
        }
    }
    private func save() {
        guard let amount = Decimal(string: amount), amount > 0 else { return }
        store.save(Commitment(id: existing?.id ?? UUID(), title: title, amount: amount, dueDate: dueDate, recurrence: recurrence, category: existing?.category ?? .bills, isActive: active, paidDates: existing?.paidDates ?? []))
        dismiss()
    }
}
