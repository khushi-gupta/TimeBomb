import SwiftUI
import WidgetKit

@main
struct TimeBombWidgetBundle: WidgetBundle {
    var body: some Widget {
        GoalWidget()
        CountdownLiveActivity()
    }
}
