//
//  LunchViewController.swift
//  CSBC
//
//  Created by Luke Redmore on 2/25/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import UIKit
import PDFKit
import WebKit

/// Displays the lunch menu for a given school in either a native PDFView or WKWebView, refreshing fresh data from Firebase on open.
class LunchViewController: CSBCViewController, WKNavigationDelegate {
    @IBOutlet weak private var pdfView: PDFView!
    @IBOutlet weak private var dateLabel: UILabel!
    @IBOutlet weak private var webView: WKWebView! {
        didSet { webView.navigationDelegate = self }
    }

    private var currentMenuURL: URL?
    private var activeLoadToken = UUID()

    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = UIFont(name: "Gotham-BookItalic", size: 17) ?? UIFont.italicSystemFont(ofSize: 17)
        label.textColor = .csbcGrayLabel
        label.isHidden = true
        return label
    }()

    private var shareButton: UIBarButtonItem!
    private var refreshButton: UIBarButtonItem!

    private var dateLabelText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return "Today is \(formatter.string(from: Date()))"
    }

    // MARK: ViewControl
    override func viewDidLoad() {
        super.viewDidLoad()
        shareButton = UIBarButtonItem(barButtonSystemItem: .action, target: self, action: #selector(shareButtonPressed))
        refreshButton = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(refreshButtonPressed))
        navigationItem.rightBarButtonItems = [shareButton, refreshButton]
        dateLabel.text = dateLabelText

        view.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        setupSchoolPickerAndBarForDefaultBehavior(topMostItems: [webView, pdfView])
        super.viewWillAppear(animated)
    }

    // MARK: Lunch Menu Displayed Methods
    override func schoolPickerValueChanged() {
        loadAndRefreshMenu(for: schoolSelected)
    }

    @objc private func refreshButtonPressed() {
        loadAndRefreshMenu(for: schoolSelected, forceShowSpinner: true)
    }

    private func loadAndRefreshMenu(for school: Schools, forceShowSpinner: Bool = false) {
        let token = UUID()
        activeLoadToken = token

        let cachedURL = LunchMenuRetriever.cachedMenuURL(for: school)
        if !forceShowSpinner, let cachedURL = cachedURL, cachedURL.isFileURL, let cachedPDF = PDFDocument(url: cachedURL) {
            currentMenuURL = cachedURL
            configurePDFView(forPDF: cachedPDF)
        } else {
            startLoading()
        }

        LunchMenuRetriever.refreshLunchMenu(for: school) { [weak self] refreshedURL in
            guard let self = self, self.activeLoadToken == token, self.schoolSelected == school else { return }
            self.currentMenuURL = refreshedURL
            self.displayMenu(from: refreshedURL)
        }
    }

    private func displayMenu(from url: URL?) {
        guard let url = url else {
            showUnavailableMessage("No lunch menu is currently available for \(schoolSelected.shortName).")
            return
        }

        if url.isFileURL || url.pathExtension.lowercased() == "pdf" {
            if let doc = PDFDocument(url: url) {
                configurePDFView(forPDF: doc)
            } else {
                showUnavailableMessage("Unable to open the lunch menu PDF for \(schoolSelected.shortName).")
            }
        } else {
            configureWebView(forDocURLString: url.absoluteString)
        }
    }

    private func startLoading() {
        statusLabel.isHidden = true
        loadingSymbol.startAnimating()
        webView.isHidden = true
        pdfView.isHidden = true
        shareButton.isEnabled = false
    }

    private func finishLoading() {
        statusLabel.isHidden = true
        if pdfView.document != nil {
            pdfView.isHidden = false
            webView.isHidden = true
        } else {
            webView.isHidden = false
            pdfView.isHidden = true
        }
        shareButton.isEnabled = (currentMenuURL != nil)
        loadingSymbol.stopAnimating()
    }

    private func showUnavailableMessage(_ message: String) {
        pdfView.document = nil
        pdfView.isHidden = true
        webView.isHidden = true
        loadingSymbol.stopAnimating()
        shareButton.isEnabled = false
        statusLabel.text = message
        statusLabel.isHidden = false
    }

    private func configurePDFView(forPDF pdf: PDFDocument) {
        pdfView.document = pdf
        pdfView.displayMode = .singlePageContinuous
        pdfView.autoScales = true
        let pdfScale = max(0.1, pdfView.scaleFactorForSizeToFit - 0.02)
        pdfView.scaleFactor = pdfScale
        pdfView.maxScaleFactor = 4.0
        pdfView.minScaleFactor = pdfScale
        finishLoading()
    }

    private func configureWebView(forDocURLString url: String) {
        let lower = url.lowercased()
        let urlStringToLoad: String
        if lower.hasSuffix(".doc") || lower.hasSuffix(".docx") {
            urlStringToLoad = "https://docs.google.com/gview?embedded=true&url=\(url)"
        } else {
            urlStringToLoad = url
        }
        guard let urlToLoad = URL(string: urlStringToLoad) else {
            showUnavailableMessage("Invalid lunch menu link for \(schoolSelected.shortName).")
            return
        }
        let request = URLRequest(url: urlToLoad, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        startLoading()
        pdfView.document = nil
        webView.load(request)
    }

    @objc private func shareButtonPressed() {
        guard loadingSymbol.isHidden, let urlToShare = currentMenuURL else { return }
        let activityViewController = UIActivityViewController(activityItems: [urlToShare], applicationActivities: nil)
        DispatchQueue.main.async {
            self.present(activityViewController, animated: true, completion: nil)
        }
    }

    // MARK: Rotational functions
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        if isMovingFromParent {
            UIDevice.current.setValue(Int(UIInterfaceOrientation.portrait.rawValue), forKey: "orientation")
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { _ in
            self.navigationController?.interactivePopGestureRecognizer?.isEnabled = !UIDevice.current.orientation.isLandscape
        }
    }

    @objc func canRotate() -> Void {}

    // MARK: WebView Methods
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishLoading()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showUnavailableMessage("Unable to load lunch menu for \(schoolSelected.shortName).")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showUnavailableMessage("Unable to load lunch menu for \(schoolSelected.shortName).")
    }
}
