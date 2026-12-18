import FocusPadKit
import SwiftUI

/// The Sessions drawer: saved Sessions as a quiet ledger (hairline-separated rows,
/// serif titles), newest first, with New Session and Delete. The open Session is tinted vermilion.
struct SessionsDrawer: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DrawerHeader(title: "Sessions") { model.closeDrawer() }
            Text(saveCaption)
                .font(.footnote)
                .foregroundStyle(Palette.textTertiary)
                .padding(.top, Space.xs)
                .accessibilityLabel("Save status")
                .accessibilityValue(saveCaption)

            HStack(spacing: Space.sm) {
                Button {
                    withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
                        model.newSession()
                    }
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text("New Session")
                            .font(.control)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(Palette.accentText)
                    .padding(.horizontal, Space.sm)
                    .frame(height: 28)
                }
                .buttonStyle(SoftButtonStyle(radius: Radius.sm, tint: Palette.accentSoft, border: Palette.accentBorder))
                .help("New Session (⇧⌘N)")
                Spacer(minLength: Space.xs)
                if !model.notes.isEmpty {
                    Text("\(model.notes.count) saved")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Palette.textTertiary)
                }
            }
            .padding(.top, Space.md)

            SectionLabel(text: "Sessions")
                .padding(.top, Space.lg)
                .padding(.bottom, Space.xs)

            if model.notes.isEmpty {
                Spacer(minLength: 0)
                EmptyState(
                    symbol: "bookmark",
                    title: "No Sessions yet",
                    hint: "Type a Task and its Context, or press ⇧⌘N to start fresh. Saved Sessions appear here.")
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.notes) { note in
                            SessionRow(
                                note: note,
                                active: note.id == model.activeNoteID,
                                load: { withAnimation(Motion.fade(reduceMotion: reduceMotion)) { model.loadNote(note) } },
                                delete: { withAnimation(Motion.fade(reduceMotion: reduceMotion)) { model.deleteNote(note) } })
                        }
                    }
                    // Gutter for the overlay scroller: the thumb never sits on Delete.
                    .padding(.trailing, Space.lg)
                    .padding(.bottom, Space.xs)
                }
                .scrollIndicators(.automatic)
            }
        }
        .drawerBody()
        .gridArea("drawer", inset: Space.sm)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sessions")
    }

    private var saveCaption: String {
        guard let newest = model.notes.first else { return "Nothing saved yet" }
        let relative = Humanize.relativeTime(newest.savedAt, now: model.now.timeIntervalSince1970)
        return "Auto-saved \(relative)"
    }
}

/// One saved Session: serif Task title, a one-line Context preview with relative time, and Delete.
/// Rows rest on hairlines like a notebook list; the open Session gets a vermilion tint and outline.
struct SessionRow: View {
    let note: SavedNote
    let active: Bool
    let load: () -> Void
    let delete: () -> Void

    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
        HStack(alignment: .top, spacing: Space.xs) {
            Button(action: load) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                        Text(note.title)
                            .font(.cardTitle)
                            .foregroundStyle(Palette.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        if active {
                            CountBadge(text: "Active")
                        }
                        Spacer(minLength: 0)
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }
                .padding(.vertical, Space.sm)
                .padding(.leading, Space.sm)
                .padding(.trailing, Space.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(active ? "This Session is open in the Panel" : "Load this Session into the Panel")
            .accessibilityLabel("Load Session \(note.title)")
            .accessibilityAddTraits(active ? .isSelected : [])

            IconButton(
                symbol: "xmark", help: "Delete Session", tint: Palette.textTertiary, size: 24, action: delete)
                .padding(.top, Space.xs)
                .accessibilityLabel("Delete Session \(note.title)")
        }
        .background {
            if active { shape.fill(Palette.accentSoft) }
        }
        .background {
            shape.fill(Palette.surfaceHover).opacity(hovering && !active ? 0.7 : 0)
        }
        .overlay {
            if active { shape.strokeBorder(Palette.accentBorder, lineWidth: 1) }
        }
        .overlay(alignment: .bottom) {
            if !active {
                Rectangle()
                    .fill(Palette.hairline)
                    .frame(height: 1)
                    .padding(.leading, Space.sm)
            }
        }
        .contentShape(shape)
        .onHover { hovering = $0 }
        .animation(Motion.hover, value: hovering)
    }

    /// The first non-empty Context line without its marker, then "· 5m ago".
    private var subtitle: String {
        let preview = note.detail
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { Self.plainLine(String($0)) }
            .first(where: { !$0.isEmpty }) ?? ""
        let relative = Humanize.relativeTime(note.savedAt, now: model.now.timeIntervalSince1970)
        return preview.isEmpty ? relative : "\(preview) · \(relative)"
    }

    static func plainLine(_ line: String) -> String {
        var text = line.trimmingCharacters(in: .whitespaces)
        for marker in ["• ", "◦ ", "▪ ", "☐ ", "☑ ", "- ", "* ", "> ", "# ", "## ", "### "] where text.hasPrefix(marker) {
            text = String(text.dropFirst(marker.count))
        }
        // Numbered item: strip a leading "12. " or "1a. " / "ii. ".
        let digits = text.prefix(while: \.isNumber)
        if !digits.isEmpty {
            let rest = text.dropFirst(digits.count)
            let letters = rest.prefix(while: { $0.isLetter })
            let afterLetters = rest.dropFirst(letters.count)
            if afterLetters.hasPrefix(". ") {
                text = String(afterLetters.dropFirst(2))
            }
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}
