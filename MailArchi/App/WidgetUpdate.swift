import MailArchiKit
import WidgetKit

enum WidgetUpdate {
    /// Nil removes the numbers from the widget.
    static func show(_ model: OverviewModel?) {
        var numbers: WidgetNumbers?
        if let stats = model?.overview?.stats, let counted = model?.loaded {
            numbers = WidgetNumbers(mails: stats.emails, attachments: stats.attachments, counted: counted)
        }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "noWidget") { return Watchdog.note("no widget") }
        let begin = Date.now
        #endif
        WidgetNumbers.save(numbers)
        #if DEBUG
        let saved = Date.now
        #endif
        WidgetCenter.shared.reloadAllTimelines()
        #if DEBUG
        Watchdog.note("widget: save \(saved.timeIntervalSince(begin)), reload \(Date.now.timeIntervalSince(saved))")
        #endif
    }
}
