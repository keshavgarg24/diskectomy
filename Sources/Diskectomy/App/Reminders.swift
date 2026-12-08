import EventKit
import Foundation

/// Puts one reminder in a "Diskectomy" list in the Reminders app. iCloud shows it on the user's iPhone, iPad and
/// Apple Watch with a notification, so no app is needed on those devices. Only used when the user turns it on.
enum ReminderBridge {
    private static let store = EKEventStore()

    private static func allowed() async -> Bool {
        if #available(macOS 14.0, *) { return (try? await store.requestFullAccessToReminders()) ?? false }
        return (try? await store.requestAccess(to: .reminder)) ?? false
    }

    /// Returns an error message, or nil on success.
    static func post(title: String, notes: String) async -> String? {
        guard await allowed() else { return "Reminders access was not allowed. You can change this in System Settings, Privacy and Security." }
        do {
            let calendar: EKCalendar
            if let existing = store.calendars(for: .reminder).first(where: { $0.title == "Diskectomy" }) { calendar = existing }
            else {
                let made = EKCalendar(for: .reminder, eventStore: store)
                made.title = "Diskectomy"
                guard let source = store.defaultCalendarForNewReminders()?.source ?? store.sources.first(where: { $0.sourceType == .calDAV }) else {
                    return "No Reminders account was found."
                }
                made.source = source
                try store.saveCalendar(made, commit: true)
                calendar = made
            }
            // Only one open reminder at a time, so they never pile up.
            let old: [EKReminder] = await withCheckedContinuation { continuation in
                store.fetchReminders(matching: store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: [calendar])) {
                    continuation.resume(returning: $0 ?? [])
                }
            }
            for reminder in old { try store.remove(reminder, commit: false) }
            let reminder = EKReminder(eventStore: store)
            reminder.calendar = calendar
            reminder.title = title
            reminder.notes = notes
            let due = Date().addingTimeInterval(60)
            reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
            reminder.addAlarm(EKAlarm(absoluteDate: due))
            try store.save(reminder, commit: false)
            try store.commit()
            return nil
        } catch { return error.localizedDescription }
    }
}
