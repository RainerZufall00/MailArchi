import MailArchiKit
import WidgetKit

enum WidgetUpdate {
    /// Nil removes the numbers from the widget.
    static func show(_ model: OverviewModel?) {
        var numbers: WidgetNumbers?
        if let stats = model?.overview?.stats, let counted = model?.loaded {
            numbers = WidgetNumbers(mails: stats.emails, attachments: stats.attachments, counted: counted)
        }
        WidgetNumbers.save(numbers)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
