//
//  ApolloWidgetsBundle.swift
//  ApolloWidgets
//
//  Created by Harsha T M on 08/04/26.
//

import WidgetKit
import SwiftUI

@main
struct ApolloWidgetsBundle: WidgetBundle {
    var body: some Widget {
        DailyProgressWidget()
        StreakWidget()
        WeeklyOverviewWidget()
        QuickStatsWidget()
    }
}
