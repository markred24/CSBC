//
//  LunchMenuRetriever.swift
//  CSBC
//
//  Created by Luke Redmore on 5/22/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import Foundation
import Firebase
import PDFKit
import SwiftyJSON

extension Notification.Name {
    static let lunchMenuDidUpdate = Notification.Name("lunchMenuDidUpdate")
}

/// Finds URLs of, downloads, and stores all the lunch menus without stale HTTP caching or concurrency races.
class LunchMenuRetriever {
    private static let defaultsKey = "LunchURLs"
    private static let stateQueue = DispatchQueue(label: "com.csbc.lunchMenuRetriever.state")

    private static let noCacheSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config)
    }()

    static func cachedMenuURL(for school: Schools) -> URL? {
        return stateQueue.sync {
            let stored = UserDefaults.standard.object([Int: URL].self, with: defaultsKey) ?? [:]
            guard let url = stored[school.rawValue] else { return nil }
            if url.isFileURL, !FileManager.default.fileExists(atPath: url.path) {
                return nil
            }
            return url
        }
    }

    private static func saveMenuURL(_ url: URL?, for school: Schools) {
        stateQueue.sync {
            var stored = UserDefaults.standard.object([Int: URL].self, with: defaultsKey) ?? [:]
            stored[school.rawValue] = url
            UserDefaults.standard.set(object: stored, forKey: defaultsKey)
        }
    }

    private static func destinationPDFURL(for school: Schools) -> URL {
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let folder = cachesDir.appendingPathComponent("LunchMenus", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("\(school.singleStringLowercase)-lunch.pdf")
    }

    private static func isPDFURL(_ url: URL) -> Bool {
        return url.pathExtension.lowercased() == "pdf"
    }

    /// Converts standard Google Drive share links into direct file download URLs so PDFs render natively in PDFView without Drive UI chrome.
    private static func directDownloadURLIfGoogleDrive(_ url: URL) -> URL? {
        guard let host = url.host?.lowercased(), host.contains("drive.google.com") else {
            return nil
        }

        // Format 1: https://drive.google.com/file/d/<FILE_ID>/view?...
        let components = url.pathComponents
        if let dIndex = components.firstIndex(of: "d"), dIndex + 1 < components.count {
            let fileID = components[dIndex + 1]
            if !fileID.isEmpty {
                return URL(string: "https://drive.google.com/uc?export=download&id=\(fileID)")
            }
        }

        // Format 2: https://drive.google.com/open?id=<FILE_ID> or /uc?id=<FILE_ID>
        if let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
           let fileID = queryItems.first(where: { $0.name == "id" })?.value,
           !fileID.isEmpty {
            return URL(string: "https://drive.google.com/uc?export=download&id=\(fileID)")
        }

        return nil
    }

    private static func notifyUpdated(school: Schools, url: URL?) {
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .lunchMenuDidUpdate,
                object: nil,
                userInfo: ["school": school.rawValue, "url": url as Any]
            )
        }
    }

    private static func fetchAndStoreMenu(from remoteURL: URL?, for school: Schools, completion: ((URL?) -> Void)? = nil) {
        guard let remoteURL = remoteURL,
              let scheme = remoteURL.scheme?.lowercased(),
              (scheme == "http" || scheme == "https") else {
            saveMenuURL(nil, for: school)
            notifyUpdated(school: school, url: nil)
            DispatchQueue.main.async { completion?(nil) }
            return
        }

        let googleDriveDownloadURL = directDownloadURLIfGoogleDrive(remoteURL)
        if let downloadURL = googleDriveDownloadURL ?? (isPDFURL(remoteURL) ? remoteURL : nil) {
            var request = URLRequest(url: downloadURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            request.setValue("no-cache", forHTTPHeaderField: "Pragma")

            let task = noCacheSession.downloadTask(with: request) { tempLocation, response, error in
                if let error = error {
                    print("Error downloading \(school.shortName) lunch menu: \(error.localizedDescription)")
                    let fallback = cachedMenuURL(for: school)
                    notifyUpdated(school: school, url: fallback)
                    DispatchQueue.main.async { completion?(fallback) }
                    return
                }

                if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                    print("HTTP \(httpResponse.statusCode) downloading \(school.shortName) lunch menu from \(downloadURL.absoluteString)")
                    let fallback = cachedMenuURL(for: school)
                    notifyUpdated(school: school, url: fallback)
                    DispatchQueue.main.async { completion?(fallback) }
                    return
                }

                guard let tempLocation = tempLocation else {
                    let fallback = cachedMenuURL(for: school)
                    notifyUpdated(school: school, url: fallback)
                    DispatchQueue.main.async { completion?(fallback) }
                    return
                }

                // Verify the downloaded file is actually a valid PDF before overwriting any cached copy.
                guard PDFDocument(url: tempLocation) != nil else {
                    print("Downloaded file for \(school.shortName) is not a valid PDF: \(downloadURL.absoluteString)")
                    if googleDriveDownloadURL != nil {
                        // Fall back to displaying non-PDF Google Drive links in the web view
                        saveMenuURL(remoteURL, for: school)
                        notifyUpdated(school: school, url: remoteURL)
                        DispatchQueue.main.async { completion?(remoteURL) }
                    } else {
                        let fallback = cachedMenuURL(for: school)
                        notifyUpdated(school: school, url: fallback)
                        DispatchQueue.main.async { completion?(fallback) }
                    }
                    return
                }

                let destinationURL = destinationPDFURL(for: school)
                do {
                    try? FileManager.default.removeItem(at: destinationURL)
                    try FileManager.default.copyItem(at: tempLocation, to: destinationURL)
                    print("\(school.shortName) Lunch Menu downloaded fresh to \(destinationURL.lastPathComponent)")
                    saveMenuURL(destinationURL, for: school)
                    notifyUpdated(school: school, url: destinationURL)
                    DispatchQueue.main.async { completion?(destinationURL) }
                } catch {
                    print("Copy Error on PDF for \(school.shortName): \(error.localizedDescription)")
                    let fallback = cachedMenuURL(for: school)
                    notifyUpdated(school: school, url: fallback)
                    DispatchQueue.main.async { completion?(fallback) }
                }
            }
            task.resume()
        } else {
            // Non-PDF link (e.g. Word doc or web URL)
            saveMenuURL(remoteURL, for: school)
            notifyUpdated(school: school, url: remoteURL)
            DispatchQueue.main.async { completion?(remoteURL) }
        }
    }

    static func downloadLunchMenus() {
        Database.database().reference(withPath: "Schools").observeSingleEvent(of: .value, with: { snapshot in
            guard let value = snapshot.value else { return }
            let schoolsJson = JSON(value)
            let urlDict: [Schools: URL?] = [
                .seton: URL(string: schoolsJson["seton"]["info"]["lunchURL"].string ?? ""),
                .saints: URL(string: schoolsJson["saints"]["info"]["lunchURL"].string ?? ""),
                .john: URL(string: schoolsJson["john"]["info"]["lunchURL"].string ?? ""),
                .james: URL(string: schoolsJson["james"]["info"]["lunchURL"].string ?? "")
            ]
            print("Lunch links found:", urlDict.mapValues { $0?.absoluteString ?? "nil" })
            for (school, url) in urlDict {
                self.fetchAndStoreMenu(from: url, for: school)
            }
        }, withCancel: { error in
            print("Failed to fetch lunch URLs from Firebase: \(error.localizedDescription)")
        })
    }

    static func refreshLunchMenu(for school: Schools, completion: ((URL?) -> Void)? = nil) {
        let schoolKey = school.singleStringLowercase
        Database.database().reference(withPath: "Schools/\(schoolKey)/info/lunchURL").observeSingleEvent(of: .value, with: { snapshot in
            let urlString = (snapshot.value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let remoteURL = URL(string: urlString)
            print("Refreshed \(school.shortName) lunchURL from Firebase: \(urlString)")
            self.fetchAndStoreMenu(from: remoteURL, for: school, completion: completion)
        }, withCancel: { error in
            print("Failed to refresh \(school.shortName) lunchURL: \(error.localizedDescription)")
            let fallback = cachedMenuURL(for: school)
            DispatchQueue.main.async { completion?(fallback) }
        })
    }
}
