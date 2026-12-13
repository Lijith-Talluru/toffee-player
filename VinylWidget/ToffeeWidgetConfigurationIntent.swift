import AppIntents
import WidgetKit

/// User-selectable Home Screen widget themes matching Toffee Player's signature poses.
public enum ToffeeWidgetTheme: String, AppEnum, CaseIterable, Sendable {
    case singingDark
    case sleepyDark
    case cozyPaper
    case dreamingDark

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Widget Style"

    public static let caseDisplayRepresentations: [ToffeeWidgetTheme: DisplayRepresentation] = [
        .singingDark: DisplayRepresentation(
            title: "Singing (Dark)",
            subtitle: "Singing Toffee on matte charcoal"
        ),
        .sleepyDark: DisplayRepresentation(
            title: "Sleepy (Dark)",
            subtitle: "Curled sleeping Toffee with Zzz"
        ),
        .cozyPaper: DisplayRepresentation(
            title: "Cozy Paper (Light)",
            subtitle: "Warm cream paper with cozy singing Toffee"
        ),
        .dreamingDark: DisplayRepresentation(
            title: "Dreaming Sakura (Dark)",
            subtitle: "Dreaming Toffee under cherry blossoms"
        ),
    ]

    public var isLightPaper: Bool {
        self == .cozyPaper
    }
}

public struct ToffeeWidgetConfigurationIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Toffee Player Style"
    public static let description = IntentDescription("Choose Toffee's pose and paper theme for this widget.")

    @Parameter(title: "Style", default: .singingDark)
    public var theme: ToffeeWidgetTheme

    public init() {}

    public init(theme: ToffeeWidgetTheme) {
        self.theme = theme
    }
}
