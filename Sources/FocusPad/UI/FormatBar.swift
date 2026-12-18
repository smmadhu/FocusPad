import SwiftUI

/// The Format Bar: heading, inline styles, and list prefixes for the Context editor.
/// Toggled by the `T` button or ⌥⌘,.
struct FormatBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 0) {
            barButton("textformat.size", help: "Heading — cycle H1, H2, H3") {
                model.formatHeading()
            }
            divider
            barButton("bold", help: "Bold") { model.formatInline("**") }
            barButton("italic", help: "Italic") { model.formatInline("*") }
            barButton("strikethrough", help: "Strikethrough") { model.formatInline("~~") }
            barButton("chevron.left.forwardslash.chevron.right", help: "Code") { model.formatInline("`") }
            divider
            barButton("list.bullet", help: "Bullet List (⌘⇧8)") { model.formatLine(.bullet) }
            barButton("list.number", help: "Numbered List (⌘⇧7)") { model.formatLine(.numbered) }
            barButton("checklist", help: "Checklist (⌘⇧9)") { model.formatLine(.checkbox) }
            Spacer(minLength: 0)
        }
        .padding(Space.xs)
        .background(
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .fill(Palette.surface))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(Palette.hairline, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Format Bar")
    }

    private func barButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
        }
        .buttonStyle(GhostIconButtonStyle(size: 28))
        .help(help)
        .accessibilityLabel(help)
    }

    private var divider: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(width: 1, height: 16)
            .padding(.horizontal, Space.xs)
    }
}
