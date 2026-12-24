import SwiftUI

/// A sheet of paper with the file type on it.
struct FileIcon: View {
    let name: String

    var body: some View {
        let type = name.split(separator: ".").dropFirst().last.map { $0.prefix(4).uppercased() } ?? ""
        Text(verbatim: type)
            .font(.system(size: 11, weight: .bold))
            .minimumScaleFactor(0.7)
            .foregroundStyle(.white)
            .padding(.bottom, 7)
            .frame(width: 36, height: 44, alignment: .bottom)
            .background(type == "PDF" ? Color(red: 0.70, green: 0.22, blue: 0.16) : Color(red: 0.36, green: 0.40, blue: 0.45),
                        in: .rect(cornerRadius: 6))
            .accessibilityHidden(true)
    }
}
