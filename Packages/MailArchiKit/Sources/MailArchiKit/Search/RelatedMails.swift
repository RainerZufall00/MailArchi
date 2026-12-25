import Foundation

/// Searches that start from a mail. The API doesn't say which mail answers which, so the subject has to do.
extension MailSummary {
    /// Everything the other side of the conversation has written.
    public var fromCorrespondent: SearchRequest? {
        correspondent.isEmpty ? nil : SearchRequest(sender: correspondent)
    }

    /// Mails with this subject, whether they are the first one or an answer. Nil if there is no subject.
    public var withSameSubject: SearchRequest? {
        let topic = subject.replacing(Self.replyMarks, with: "")
        // The server takes the subject literally, except that it can't contain quotation marks. So the longest part
        // without any has to do.
        let part = topic.split(separator: "\"").max { $0.count < $1.count }?.trimmingCharacters(in: .whitespaces) ?? ""
        return part.isEmpty ? nil : SearchRequest(subject: part)
    }

    /// "Re: AW: ", "Fwd: ", "Re[2]: "
    private static var replyMarks: Regex<Substring> {
        #/^\s*(?:(?:re|aw|antw|antwort|sv|fw|fwd|wg)(?:\[\d+\])?\s*:\s*)+/#.ignoresCase()
    }
}
