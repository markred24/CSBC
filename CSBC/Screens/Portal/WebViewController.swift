//
//  WebViewController.swift
//  CSBC
//
//  Created by Luke Redmore on 3/8/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import UIKit
import WebKit

/// Loads FACTS Family Portal in WKWebView with custom navigation controls
class WebViewController: CSBCViewController, WKNavigationDelegate, WKUIDelegate {
    @IBOutlet private var webView: WKWebView! { didSet {
        webView.configuration.preferences.javaScriptEnabled = true
        webView.configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
    } }
    @IBOutlet weak private var myProgressView: UIProgressView!

    private let factsPortalURLString = "https://sis.factsmgt.com/family-portal/"
    private var linkLoaded = false
    
    //MARK: View Control
    override func viewDidLoad() {
        super.viewDidLoad()
        loadPortal()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !linkLoaded {
            loadPortal()
        }
    }
    private func loadPortal() {
        if let urlToLoad = URL(string: factsPortalURLString) {
            webView.load(URLRequest(url: urlToLoad))
            linkLoaded = true
        }
    }
    
    
    //MARK: WebView Delegate Methods
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        myProgressView.progressTintColor = .csbcYellow
        myProgressView.setProgress(0.0, animated: false)
        myProgressView.progressTintColor = .blue
        myProgressView.setProgress(0.1, animated: true)
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        myProgressView.setProgress(1.0, animated: true)
        Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(removeProgressBar), userInfo: nil, repeats: false)
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
    
    
    //MARK: Custom WebView Action Buttons
    @objc private func removeProgressBar() {
        myProgressView.progressTintColor = .csbcYellow
    }
    @IBAction private func backButtonPressed(_ sender: Any) {
        webView.goBack()
    }
    @IBAction private func forwardButtonPressed(_ sender: Any) {
        webView.goForward()
    }
    @IBAction private func refreshButtonPressed(_ sender: Any) {
        webView.reload()
    }
}
