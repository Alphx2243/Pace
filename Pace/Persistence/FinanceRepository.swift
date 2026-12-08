import CoreData
import Foundation

@MainActor final class FinanceRepository {
    let container: NSPersistentContainer
    private let context: NSManagedObjectContext

    init(inMemory: Bool = false, storeURL: URL? = nil) throws {
        container = NSPersistentContainer(name: "Pace", managedObjectModel: Self.model())
        let description = NSPersistentStoreDescription()
        if inMemory { description.url = URL(fileURLWithPath: "/dev/null") }
        else if let storeURL { description.url = storeURL }
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }
        context = container.viewContext
        context.automaticallyMergesChangesFromParent = true
    }

    private static func attribute(_ name: String, _ type: NSAttributeType, optional: Bool = false) -> NSAttributeDescription {
        let item = NSAttributeDescription(); item.name = name; item.attributeType = type; item.isOptional = optional; return item
    }
    private static func entity(_ name: String, _ attributes: [NSAttributeDescription]) -> NSEntityDescription {
        let item = NSEntityDescription(); item.name = name; item.managedObjectClassName = NSStringFromClass(NSManagedObject.self); item.properties = attributes; return item
    }
    private static func model() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        model.entities = [
            entity("ProfileRecord", [attribute("openingBalance", .decimalAttributeType), attribute("openingDate", .dateAttributeType), attribute("currency", .stringAttributeType), attribute("nextPayday", .dateAttributeType, optional: true), attribute("savingsReserve", .decimalAttributeType), attribute("expectedIncome", .decimalAttributeType), attribute("isDemo", .booleanAttributeType)]),
            entity("TransactionRecord", [attribute("id", .UUIDAttributeType), attribute("title", .stringAttributeType), attribute("amount", .decimalAttributeType), attribute("type", .stringAttributeType), attribute("category", .stringAttributeType), attribute("date", .dateAttributeType), attribute("note", .stringAttributeType)]),
            entity("CommitmentRecord", [attribute("id", .UUIDAttributeType), attribute("title", .stringAttributeType), attribute("amount", .decimalAttributeType), attribute("dueDate", .dateAttributeType), attribute("recurrence", .stringAttributeType), attribute("category", .stringAttributeType), attribute("isActive", .booleanAttributeType), attribute("paidDates", .binaryDataAttributeType)])
        ]
        return model
    }

    func load() throws -> (AccountProfile?, [Transaction], [Commitment]) {
        let profiles = try context.fetch(NSFetchRequest<NSManagedObject>(entityName: "ProfileRecord"))
        let profile = profiles.first.map {
            AccountProfile(openingBalance: ($0.value(forKey: "openingBalance") as? NSDecimalNumber)?.decimalValue ?? 0,
                           openingDate: $0.value(forKey: "openingDate") as? Date ?? .now,
                           currency: $0.value(forKey: "currency") as? String ?? "INR",
                           nextPayday: $0.value(forKey: "nextPayday") as? Date,
                           savingsReserve: ($0.value(forKey: "savingsReserve") as? NSDecimalNumber)?.decimalValue ?? 0,
                           expectedIncome: ($0.value(forKey: "expectedIncome") as? NSDecimalNumber)?.decimalValue ?? 0,
                           isDemo: $0.value(forKey: "isDemo") as? Bool ?? false)
        }
        let transactionRequest = NSFetchRequest<NSManagedObject>(entityName: "TransactionRecord")
        transactionRequest.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
        transactionRequest.fetchBatchSize = 100
        let transactions = try context.fetch(transactionRequest).compactMap { record -> Transaction? in
            guard let id = record.value(forKey: "id") as? UUID,
                  let title = record.value(forKey: "title") as? String,
                  let amount = (record.value(forKey: "amount") as? NSDecimalNumber)?.decimalValue,
                  let type = EntryType(rawValue: record.value(forKey: "type") as? String ?? ""),
                  let category = Category(rawValue: record.value(forKey: "category") as? String ?? ""),
                  let date = record.value(forKey: "date") as? Date else { return nil }
            return Transaction(id: id, title: title, amount: amount, type: type, category: category, date: date, note: record.value(forKey: "note") as? String ?? "")
        }
        let commitmentRequest = NSFetchRequest<NSManagedObject>(entityName: "CommitmentRecord")
        commitmentRequest.sortDescriptors = [NSSortDescriptor(key: "dueDate", ascending: true)]
        commitmentRequest.fetchBatchSize = 100
        let commitments = try context.fetch(commitmentRequest).compactMap { record -> Commitment? in
            guard let id = record.value(forKey: "id") as? UUID,
                  let title = record.value(forKey: "title") as? String,
                  let amount = (record.value(forKey: "amount") as? NSDecimalNumber)?.decimalValue,
                  let dueDate = record.value(forKey: "dueDate") as? Date,
                  let recurrence = Recurrence(rawValue: record.value(forKey: "recurrence") as? String ?? "") else { return nil }
            let dates = (record.value(forKey: "paidDates") as? Data).flatMap { try? JSONDecoder().decode(Set<Date>.self, from: $0) } ?? []
            return Commitment(id: id, title: title, amount: amount, dueDate: dueDate, recurrence: recurrence, category: Category(rawValue: record.value(forKey: "category") as? String ?? "") ?? .bills, isActive: record.value(forKey: "isActive") as? Bool ?? true, paidDates: dates)
        }
        return (profile, transactions, commitments)
    }

    private func record(_ entity: String, id: UUID) throws -> NSManagedObject {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        if let existing = try context.fetch(request).first { return existing }
        return NSEntityDescription.insertNewObject(forEntityName: entity, into: context)
    }
    func save(_ profile: AccountProfile) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: "ProfileRecord")
        let record = try context.fetch(request).first ?? NSEntityDescription.insertNewObject(forEntityName: "ProfileRecord", into: context)
        record.setValue(NSDecimalNumber(decimal: profile.openingBalance), forKey: "openingBalance")
        record.setValue(profile.openingDate, forKey: "openingDate")
        record.setValue(profile.currency, forKey: "currency")
        record.setValue(profile.nextPayday, forKey: "nextPayday")
        record.setValue(NSDecimalNumber(decimal: profile.savingsReserve), forKey: "savingsReserve")
        record.setValue(NSDecimalNumber(decimal: profile.expectedIncome), forKey: "expectedIncome")
        record.setValue(profile.isDemo, forKey: "isDemo")
        try context.save()
    }
    func save(_ transaction: Transaction) throws {
        let record = try record("TransactionRecord", id: transaction.id)
        record.setValue(transaction.id, forKey: "id"); record.setValue(transaction.title, forKey: "title")
        record.setValue(NSDecimalNumber(decimal: transaction.amount), forKey: "amount")
        record.setValue(transaction.type.rawValue, forKey: "type"); record.setValue(transaction.category.rawValue, forKey: "category")
        record.setValue(transaction.date, forKey: "date"); record.setValue(transaction.note, forKey: "note")
        try context.save()
    }
    func save(_ commitment: Commitment) throws {
        let record = try record("CommitmentRecord", id: commitment.id)
        record.setValue(commitment.id, forKey: "id"); record.setValue(commitment.title, forKey: "title")
        record.setValue(NSDecimalNumber(decimal: commitment.amount), forKey: "amount")
        record.setValue(commitment.dueDate, forKey: "dueDate"); record.setValue(commitment.recurrence.rawValue, forKey: "recurrence")
        record.setValue(commitment.category.rawValue, forKey: "category"); record.setValue(commitment.isActive, forKey: "isActive")
        record.setValue(try JSONEncoder().encode(commitment.paidDates), forKey: "paidDates")
        try context.save()
    }
    func delete(_ entity: String, id: UUID) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        for record in try context.fetch(request) { context.delete(record) }
        try context.save()
    }
    func reset() throws {
        for entity in ["ProfileRecord", "TransactionRecord", "CommitmentRecord"] {
            let request = NSFetchRequest<NSManagedObject>(entityName: entity)
            for record in try context.fetch(request) { context.delete(record) }
        }
        try context.save()
    }
}
