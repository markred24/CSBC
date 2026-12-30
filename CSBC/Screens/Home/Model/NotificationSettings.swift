//
//  NotificationSettings.swift
//  CSBC
//
//  Created by Luke Redmore on 6/3/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import Foundation

/// Custom struct containing user's notification preferences
struct NotificationSettings : Codable {
    var shouldDeliver : Bool
    var schools : [Bool]
    var dailyNotificationHour : Int?
    var dailyNotificationMinute : Int?

    var resolvedHour : Int { dailyNotificationHour ?? 7 }
    var resolvedMinute : Int { dailyNotificationMinute ?? 0 }
    
    func printNotifData() {
        print("-----------NOTIFICATION SETTINGS-----------")
        print("shouldDeliver (daily): \(shouldDeliver)")
        print("dailyNotificationTime: \(String(format: "%02d:%02d", resolvedHour, resolvedMinute))")
        print("schools: [", terminator: "")
        print("\(schools[0]), ", terminator: "")
        print("\(schools[1]), ", terminator: "")
        print("\(schools[2]), ", terminator: "")
        print("\(schools[3])] ")
        print("-------------------------------------------")
    }
}
