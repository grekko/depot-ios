import AppIntents
import DepotKit
import SwiftUI
import WidgetKit

@main
struct PositionenBundle: WidgetBundle {
    var body: some Widget {
        PositionenWidget()
        LimitnaeheLiveActivity()
    }
}

/// The Positionen-Widget (docs/spec/widget.md): the Depot's most valuable positions from the Widget-API and how far
/// each is up or down. A tap just opens the app.
struct PositionenWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Positionen", intent: SchluesselIntent.self, provider: Provider()) { entry in
            // Always pure black and dark, whatever the Home Screen's appearance: the Main Operator's eyes need the contrast.
            PositionenView(entry: entry)
                .environment(\.colorScheme, .dark)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName(String(localized: "widget.name", defaultValue: "Positionen"))
        .description(String(localized: "widget.description",
                            defaultValue: "Die wertvollsten Positionen und wie weit sie im Plus oder Minus sind."))
        // Small is about 135 pt wide on iPad: too narrow for a row's label (spec PW-1).
        .supportedFamilies(UIDevice.current.userInterfaceIdiom == .pad ? [.systemMedium] : [.systemSmall, .systemMedium])
    }
}

/// Long-press › Widget bearbeiten: the Schlüssel is the Depot's Widget-Token, pasted once.
struct SchluesselIntent: WidgetConfigurationIntent {
    static let title = LocalizedStringResource("widget.name", defaultValue: "Positionen")
    static let description = IntentDescription(
        LocalizedStringResource("widget.description",
                                defaultValue: "Die wertvollsten Positionen und wie weit sie im Plus oder Minus sind."))

    @Parameter(title: LocalizedStringResource("widget.key", defaultValue: "Schlüssel"))
    var schluessel: String?
}

struct Entry: TimelineEntry {
    enum Problem { case needsKey, stale }
    var date = Date.now
    var summary: WidgetSummary?
    var problem: Problem?
}

struct Provider: AppIntentTimelineProvider {
    /// Release always asks depot.grekko.de; Debug reads `DepotBaseURL` from Info.plist (build setting
    /// `DEPOT_BASE_URL`), so a simulator build can point at bin/stub-server. The widget can't read the app's defaults.
    static let api: WidgetAPI = {
        #if DEBUG
        if let value = Bundle.main.object(forInfoDictionaryKey: "DepotBaseURL") as? String, let url = URL(string: value) {
            return WidgetAPI(base: url)
        }
        #endif
        return WidgetAPI(base: URL(string: "https://depot.grekko.de")!)
    }()

    /// The last good answer, in the extension's own defaults: WidgetKit never hands back the previous entry.
    static let lastKey = "letzteAntwort"

    func placeholder(in context: Context) -> Entry { Entry(summary: .sample) }

    func snapshot(for configuration: SchluesselIntent, in context: Context) async -> Entry {
        context.isPreview ? Entry(summary: .sample) : await entry(for: configuration)
    }

    /// A second entry at the next local midnight, so the footer gains its date (PW-10) even when iOS doesn't reload.
    func timeline(for configuration: SchluesselIntent, in context: Context) async -> Timeline<Entry> {
        let entry = await entry(for: configuration)
        var midnight = entry
        midnight.date = WidgetSummary.nextMidnight(after: entry.date)
        return Timeline(entries: [entry, midnight], policy: .after(.now.addingTimeInterval(15 * 60)))
    }

    func entry(for configuration: SchluesselIntent) async -> Entry {
        let api = Self.api
        guard let request = api.request(key: configuration.schluessel) else { return Entry(problem: .needsKey) }
        let answer = try? await URLSession.shared.data(for: request)
        switch api.outcome(data: answer?.0, response: answer?.1) {
        case .summary(let summary):
            UserDefaults.standard.set(answer?.0, forKey: Self.lastKey)
            return Entry(summary: summary)
        case .needsKey:
            return Entry(problem: .needsKey)
        case .keepLast:
            let last = UserDefaults.standard.data(forKey: Self.lastKey).flatMap { try? WidgetSummary.decode($0) }
            return Entry(summary: last, problem: .stale)
        }
    }
}

extension WidgetSummary {
    /// The widget gallery's preview: made-up positions, never real ones.
    static let sample = try? WidgetSummary.decode(Data("""
        {"generated_at":"2026-11-10T09:00:00+01:00","live":true,"positions":[
        {"isin":"A","ticker":"SAP","depot":"scalable","buy_price":"180.00","price":"201.00","value":"8040.00","unrealized":"840.00","unrealized_ratio":"0.1167","sell_order_ratio":"0.1500"},
        {"isin":"B","ticker":"AAPL","depot":"ing","buy_price":"215.00","price":"198.00","value":"5940.00","unrealized":"-510.00","unrealized_ratio":"-0.0791"},
        {"isin":"C","ticker":"MSFT","depot":"ing","buy_price":"390.00","price":"412.00","value":"4120.00","unrealized":"220.00","unrealized_ratio":"0.0564"},
        {"isin":"D","ticker":"NVDA","depot":"scalable","buy_price":"120.00","price":"131.00","value":"2620.00","unrealized":"220.00","unrealized_ratio":"0.0917"},
        {"isin":"E","ticker":"ASML","depot":"ing","buy_price":"690.00","price":"655.00","value":"1965.00","unrealized":"-105.00","unrealized_ratio":"-0.0507"}]}
        """.utf8))
}

extension WidgetSummary.Tone {
    /// Cyan and orange, not green and red: the Main Operator has a red/green deficiency. The sign carries it too.
    var color: Color {
        switch self {
        case .gain: .cyan
        case .loss: .orange
        case .stale, .neutral: .secondary
        }
    }
}

struct PositionenView: View {
    /// Top positions shown, in both sizes (PW-1).
    static let limit = 5
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.problem == .needsKey {
            Message(title: String(localized: "widget.needsKey", defaultValue: "Schlüssel fehlt oder falsch"),
                    detail: String(localized: "widget.needsKey.detail", defaultValue: "Lange drücken › Widget bearbeiten"))
        } else if let summary = entry.summary {
            VStack(alignment: .leading, spacing: family == .systemSmall ? 5 : 3) {
                let rows = summary.rows(limit: Self.limit)
                if rows.isEmpty {
                    Text(String(localized: "widget.empty", defaultValue: "Keine Positionen"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                let locks = rows.contains { $0.order != nil }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    PositionRow(row: row, locks: locks)
                }
                Spacer(minLength: 0)
                Footer(summary: summary, stale: entry.problem == .stale, now: entry.date)
            }
        } else {
            Message(title: String(localized: "widget.offline", defaultValue: "Depot nicht erreichbar"),
                    detail: String(localized: "widget.offline.detail", defaultValue: "Neuer Versuch in 15 Minuten"))
        }
    }
}

/// Sizes of a row, per widget family (Depot ADR 0015 rule 6): no figure shrinks below 10 pt; a wider one is cut
/// ("+1.234,…") instead. Medium's percent column fits "−100,0 %", its lock "123,5 % 🔒". Small's percent fits
/// "−12,3 %" and its lock "12,5 % 🔒" (no "/", Main Operator 2026-11-13) with an 8 pt 🔒 and 2 pt gaps, which on an iPhone 17
/// leaves its ticker about 27 pt: four letters whole, also wide ones ("AMZN", "MRNA"), and "BRK.B"; "GOOGL" is cut
/// ("GO…"). On an iPhone SE's narrower small widget every ticker next to a lock column is cut to "…" (PW-9).
struct RowMetrics {
    var spacing: CGFloat
    var percentSize: CGFloat, percentWidth: CGFloat
    var lockSize: CGFloat, lockWidth: CGFloat
    /// The 🔒 itself; small's is smaller so the ticker keeps its room.
    var lockIconSize: CGFloat
    /// The floor a too-wide figure shrinks to; the ticker has its own, below which it is cut ("GOO…").
    var rowScale: CGFloat, labelScale: CGFloat, percentScale: CGFloat, lockScale: CGFloat
    var labelPriority: Double

    static let small = RowMetrics(spacing: 2, percentSize: 12, percentWidth: 46, lockSize: 10,
                                  lockWidth: 50, lockIconSize: 8, rowScale: 0.85, labelScale: 0.7,
                                  percentScale: 0.85, lockScale: 1, labelPriority: 1)
    static let medium = RowMetrics(spacing: 6, percentSize: 12, percentWidth: 60, lockSize: 11,
                                   lockWidth: 64, lockIconSize: 11, rowScale: 10.0 / 11, labelScale: 0.6,
                                   percentScale: 0.85, lockScale: 10.0 / 11, labelPriority: 0)
}

/// One line per position: label, value and result (medium only), percent and, when any shown row has one, a column
/// for the lock. Never wraps: too wide, a figure shrinks into its column.
struct PositionRow: View {
    let row: WidgetSummary.Row
    let locks: Bool
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let medium = family != .systemSmall
        let m = medium ? RowMetrics.medium : .small
        HStack(spacing: m.spacing) {
            Text(row.label)
                .font(.system(size: 12, weight: .bold))
                .minimumScaleFactor(m.labelScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(m.labelPriority)
            // Fixed widths with tabular digits: each column's digits stack across the rows.
            if medium {
                Spacer(minLength: 4)
                Text(row.value)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 54, alignment: .trailing)
                Text(row.result ?? "")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(row.resultTone.color)
                    .frame(width: 54, alignment: .trailing)
            }
            Text(row.percent)
                .font(.system(size: m.percentSize, weight: .bold).monospacedDigit())
                .foregroundStyle(row.percentTone.color)
                .frame(width: m.percentWidth, alignment: .trailing)
                .minimumScaleFactor(m.percentScale)
            if locks {
                // A too-wide lock cuts its number ("−12,… 🔒"), never the 🔒.
                HStack(spacing: 0) {
                    if let order = row.order {
                        Text(order).minimumScaleFactor(m.lockScale)
                        Text("\u{00A0}🔒").font(.system(size: m.lockIconSize)).fixedSize()
                    }
                }
                .font(.system(size: m.lockSize).monospacedDigit())
                .frame(width: m.lockWidth, alignment: .trailing)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(m.rowScale)
    }
}

/// The answer's time and the summed result; old answers in yellow, small's on a line of its own (PW-3, PW-10).
struct Footer: View {
    let summary: WidgetSummary
    let stale: Bool
    let now: Date
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let medium = family != .systemSmall
        let time = summary.time(now: now) ?? ""
        let timeSize: CGFloat = medium ? 11 : 10
        VStack(alignment: .leading, spacing: 1) {
            if stale && !medium {
                Text(String(localized: "widget.stale.small", defaultValue: "nicht aktualisiert"))
                    .font(.system(size: 10))
                    .foregroundStyle(.yellow)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(stale && medium ? String(localized: "widget.stale", defaultValue: "\(time) · nicht aktualisiert") : time)
                    .font(.system(size: timeSize).monospacedDigit())
                    .foregroundStyle(stale ? .yellow : .secondary)
                    .minimumScaleFactor(10 / timeSize)  // never under 10 pt
                Spacer(minLength: 2)
                if let total = summary.total(limit: PositionenView.limit) {
                    Text(total.text)
                        .font(.system(size: medium ? 15 : 10, weight: medium ? .semibold : .bold).monospacedDigit())
                        .foregroundStyle(total.tone.color)
                        .layoutPriority(1)
                }
            }
        }
        .lineLimit(1)
    }
}

struct Message: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.bold())
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
