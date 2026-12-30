//
//  NotificationController.swift
//  CSBC
//
//  Created by Luke Redmore on 5/22/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import Foundation
import UserNotifications
import Firebase
import FirebaseMessaging

/// Retrieves user's notification preferences and subscribes users to push notifications
class NotificationController {
    private static let userDefaults = UserDefaults.standard
    
    private static var timeFormatter : DateFormatter {
        let fmt = DateFormatter()
        fmt.dateFormat = "h:mm a"
        fmt.amSymbol = "AM"
        fmt.pmSymbol = "PM"
        return fmt
    }
    private static var dateStringFormatter : DateFormatter {
        let fmt = DateFormatter()
        fmt.dateFormat = "MM/dd/yyyy"
        return fmt
    }
    
    static var notificationSettings : NotificationSettings {
        get {
            if let data = UserDefaults.standard.value(forKey:"Notifications") as? Data,
                let notificationSettings = try? PropertyListDecoder().decode(NotificationSettings.self, from: data) {
                return notificationSettings
            } else {
                let notifs = NotificationSettings(
                    shouldDeliver: true,
                    schools: [true, true, true, true],
                    dailyNotificationHour: 7,
                    dailyNotificationMinute: 0
                )
                self.userDefaults.set(try? PropertyListEncoder().encode(notifs), forKey: "Notifications")
                return notifs
            }
        }
        set {
            print("Notification settings did update:")
            newValue.printNotifData()
            subscribeToPushNotificationTopics(newValue)
            userDefaults.set(try? PropertyListEncoder().encode(newValue), forKey: "Notifications")
            DailyNotificationScheduler.reschedule(settings: newValue)
        }
    }
    
    static func subscribeToPushNotificationTopics(_ settings : NotificationSettings = notificationSettings) {
        let topicArray = ["setonNotifications","johnNotifications","saintsNotifications","jamesNotifications"]
        Messaging.messaging().subscribe(toTopic: "appUser") { error in
            if let error = error { print("Error subscribing to appUser: \(error)") }
            else { print("Subscribed to appUser") }
        }
        // Opt out of legacy server-pushed 7 AM day notifications; daily notifications are now scheduled locally at the user's chosen time.
        Messaging.messaging().subscribe(toTopic: "notReceivingNotifications") { error in
            if let error = error { print("Error subscribing to notReceivingNotifications: \(error)") }
            else { print("Subscribed to notReceivingNotifications") }
        }
        for i in 0..<4 {
            if settings.schools[i] {
                Messaging.messaging().subscribe(toTopic: topicArray[i]) { error in
                    if let error = error { print("Error subscribing to topics: \(error)") }
                    else { print("Subscribed to \(topicArray[i])") }
                }
            } else {
                Messaging.messaging().unsubscribe(fromTopic: topicArray[i]) { error in
                    if let error = error { print("Error unsubscribing from topics: \(error)") }
                    else { print("Unsubscribed from \(topicArray[i])") }
                }
            }
            Analytics.setUserProperty("\(settings.schools[i])", forName: topicArray[i])
        }
        DailyNotificationScheduler.reschedule(settings: settings)
        
        
        #if DEBUG
        Messaging.messaging().subscribe(toTopic: "debugDevice") { error in
            if let error = error { print("Error subscribing to topics: \(error)") }
            else { print("Subscribed to debugDevice") }
        }
        #else
        Messaging.messaging().unsubscribe(fromTopic: "debugDevice") { error in
            if let error = error { print("Error unsubscribing from topics: \(error)") }
            else { print("Unsubscribed from debugDevice") }
        }
        #endif
    }
}


