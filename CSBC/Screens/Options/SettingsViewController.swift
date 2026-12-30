//
//  SettingsViewController.swift
//  CSBC
//
//  Created by Luke Redmore on 3/13/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import UIKit

///Controls all settings switches and receives time from datePicker. Updates Firebase through NotificationController
class SettingsViewController: UITableViewController  {
    @IBOutlet private var settingsSwitch: [UISwitch]!
    @IBOutlet weak private var copyrightLabel: UILabel! { didSet {
        copyrightLabel.text = "© \(Date().yearString()) Catholic Schools of Broome County"
        }}
    @IBOutlet weak private var versionLabel: UILabel! { didSet {
        versionLabel.text = Bundle.versionString
        } }
    @IBOutlet weak var secondAdminSettingsLabel: UILabel!

    private lazy var deliverNotificationsSwitch: UISwitch = {
        let toggle = UISwitch()
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.addTarget(self, action: #selector(notificationOptInToggled(_:)), for: .valueChanged)
        return toggle
    }()

    private lazy var dailyNotificationTimePicker: UIDatePicker = {
        let picker = UIDatePicker()
        picker.translatesAutoresizingMaskIntoConstraints = false
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .compact
        picker.tintColor = .csbcYellow
        picker.addTarget(self, action: #selector(dailyNotificationTimeChanged(_:)), for: .valueChanged)
        return picker
    }()

    private lazy var dailyNotificationsCell: UITableViewCell = {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.backgroundColor = .secondarySystemGroupedBackground

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Daily Notifications"
        label.font = UIFont(name: "Gotham-Medium", size: 19) ?? UIFont.systemFont(ofSize: 19, weight: .medium)
        label.textColor = .csbcGrayLabel

        cell.contentView.addSubview(label)
        cell.contentView.addSubview(deliverNotificationsSwitch)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            label.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: deliverNotificationsSwitch.leadingAnchor, constant: -10),
            deliverNotificationsSwitch.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -20),
            deliverNotificationsSwitch.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor)
        ])
        return cell
    }()

    private lazy var notificationTimeCell: UITableViewCell = {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.backgroundColor = .secondarySystemGroupedBackground

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Notification Time"
        label.font = UIFont(name: "Gotham-Medium", size: 19) ?? UIFont.systemFont(ofSize: 19, weight: .medium)
        label.textColor = .csbcGrayLabel

        cell.contentView.addSubview(label)
        cell.contentView.addSubview(dailyNotificationTimePicker)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            label.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: dailyNotificationTimePicker.leadingAnchor, constant: -10),
            dailyNotificationTimePicker.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
            dailyNotificationTimePicker.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor)
        ])
        return cell
    }()

    private let userDefaults = UserDefaults.standard
    private var notificationSchool : Int? { UserDefaults.standard.value(forKey: "notificationSchool") as? Int }
    private var allSchoolsOff : Bool {
        !settingsSwitch[0].isOn && !settingsSwitch[1].isOn && !settingsSwitch[2].isOn && !settingsSwitch[3].isOn
    }
    private var allSchoolsOn : Bool {
        settingsSwitch[0].isOn && settingsSwitch[1].isOn && settingsSwitch[2].isOn && settingsSwitch[3].isOn
    }


    //MARK: View Control
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        for i in 0..<4 { settingsSwitch[i].isOn = NotificationController.notificationSettings.schools[i] }
        settingsSwitch[4].isOn = userDefaults.value(forKey: "showAllSchools") as? Bool ?? true
        deliverNotificationsSwitch.isOn = NotificationController.notificationSettings.shouldDeliver
        configureDailyTimePicker()
        configureAdminLabels()
        tableView.reloadData()
    }

    private func configureDailyTimePicker() {
        let settings = NotificationController.notificationSettings
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = settings.resolvedHour
        comps.minute = settings.resolvedMinute
        if let date = Calendar.current.date(from: comps) {
            dailyNotificationTimePicker.setDate(date, animated: false)
        }
    }


    //MARK: Button Listeners
    @IBAction private func settingsSwitchToggled(_ sender: UIButton?) { //school switches
        guard let tag = sender?.tag else { return }
        NotificationController.notificationSettings.schools[tag - 1] = settingsSwitch[tag - 1].isOn
        showAllSchoolsSwitchToggled(nil)
    }
    @IBAction private func showAllSchoolsSwitchToggled(_ sender: UIButton?) { //Ensures everything isn't off or everything is on
        if allSchoolsOff || allSchoolsOn {
            settingsSwitch[4].setOn(true, animated: true)
        }
        userDefaults.set(settingsSwitch[4].isOn, forKey: "showAllSchools")
    }
    @objc private func notificationOptInToggled(_ sender: UISwitch) { //daily notifications switch (independent of admin push notifications)
        let wasEnabled = NotificationController.notificationSettings.shouldDeliver
        let isEnabled = sender.isOn
        NotificationController.notificationSettings.shouldDeliver = isEnabled
        guard wasEnabled != isEnabled else { return }
        let timeRow = IndexPath(row: 1, section: 2)
        if isEnabled {
            tableView.insertRows(at: [timeRow], with: .fade)
        } else {
            tableView.deleteRows(at: [timeRow], with: .fade)
        }
    }
    @objc private func dailyNotificationTimeChanged(_ sender: UIDatePicker) {
        let components = Calendar.current.dateComponents([.hour, .minute], from: sender.date)
        var updated = NotificationController.notificationSettings
        updated.dailyNotificationHour = components.hour ?? 7
        updated.dailyNotificationMinute = components.minute ?? 0
        NotificationController.notificationSettings = updated
    }


    //MARK: Other methods
    func refreshTable() { //Called by container on login state change
        tableView.reloadData()
        configureAdminLabels()
    }
    private func configureAdminLabels() {
        let SCHOOL_NOTIF_INFO = ["Seton Families", "St. John's Families", "All Saints Families", "St. James Families", "All Users"]
        if notificationSchool != nil {
            secondAdminSettingsLabel.text = "Send A Notification (To \(SCHOOL_NOTIF_INFO[notificationSchool!]))"
        } else {
            secondAdminSettingsLabel.text = ""
        }
    }

    private func errorSending(_ error: String) {
        print("Error sending composer result:", error)
        let detail = error.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = detail.isEmpty
            ? "The message could not be sent. Please check your connection and try again."
            : "The message could not be sent: \(detail)"
        self.alert("An error occurred", message: message)
    }


    // MARK: - Table View Data Source & Delegate Methods
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 2 {
            return NotificationController.notificationSettings.shouldDeliver ? 2 : 1
        } else if section == 3 {
            if notificationSchool != nil {
                return 1
            } else {
                return 0
            }
        } else {
            return super.tableView(tableView, numberOfRowsInSection: section)
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 2 {
            return indexPath.row == 0 ? dailyNotificationsCell : notificationTimeCell
        }
        return super.tableView(tableView, cellForRowAt: indexPath)
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if indexPath.section == 2 {
            return indexPath.row == 0 ? 48 : 52
        }
        return UITableView.automaticDimension
    }

    override func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        if indexPath.section == 2 {
            return indexPath.row == 0 ? 48 : 52
        }
        return 44
    }

    override func tableView(_ tableView: UITableView, indentationLevelForRowAt indexPath: IndexPath) -> Int {
        return 0
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        return false
    }

    override func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        return .none
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 3 && notificationSchool != nil {
            return "Admin Settings"
        } else if section == 3 {
            return nil
        } else {
            return super.tableView(tableView, titleForHeaderInSection: section)
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 4, indexPath.row == 0 { //STEM NIGHT
            guard #available(iOS 13.0, *) else {
                alert("Not supported", message: "Please upgrade to iOS 13 to access exclusive STEM Night features.")
                return
            }
            present(STEMNavigationController(), animated: true)
        } else if indexPath.section == 4, indexPath.row == 1 { //REPORT ISSUE
            let reportIssueVC = ComposerViewController(configuration: ComposerViewController.reportIssueConfiguration) { text in
                let params : [String : String] = [
                    "message": "<i>App version: \(Bundle.versionString)</i>\n<hr>\n\(text)",
                    "senderName": "CSBC App Issue",
                    "subject": "New App Issue: \(Date().dateString())"
                ]
                CustomNetworking.sendPostRequest(url: APIEndpoints.SEND_REPORT_EMAIL_FUNCTION_URL, body: params) { response in
                    DispatchQueue.main.async {
                        print(response)
                        guard response.status == 200 else { self.errorSending(response.message); return }
                        self.alert("Report successfully submitted")
                    }
                }
            }
            present(reportIssueVC, animated: true)
        } else if indexPath.section == 3, indexPath.row == 0, self.notificationSchool != nil { //SEND NOTIFICATION
            let notificationVC = ComposerViewController(configuration: ComposerViewController.notificationConfiguration) { text in
                let params : [String : String] = [
                    "message": text,
                    "schoolInt": String(self.notificationSchool!)
                ]
                CustomNetworking.sendPostRequest(url: APIEndpoints.SEND_ADMIN_NOTIFICATION_FUNCTION_URL, body: params) { response in
                    DispatchQueue.main.async {
                        guard response.status == 200 else { self.errorSending(response.message); return }
                        self.alert("Notification successfully sent")
                    }
                }
            }
            present(notificationVC, animated: true)
        }
    }
}
