//
//  CSBCSearchUI.swift
//  CSBC
//
//  Created by Luke Redmore on 12/11/19.
//  Copyright © 2019 Catholic Schools of Broome County. All rights reserved.
//

import UIKit

class CSBCSearchUI : UIView {
    var startingHeaderHeight : CGFloat {
        if #available(iOS 13.0, *) {
            return SearchScrollDelegate.maxHeaderHeight
        } else {
            return SearchScrollDelegate.minHeaderHeight
        }
    }
    lazy var headerHeightConstraint = header.heightAnchor.constraint(equalToConstant: startingHeaderHeight)
    lazy var backgroundButton = createBackgroundButton()
    let emptyDataLabel = UILabel()
    
    private let header = UIView()
    private let bar = UIView()
    private var topLinkContainer : UIView?
    private var contentTopAnchor : NSLayoutYAxisAnchor {
        return topLinkContainer?.bottomAnchor ?? header.bottomAnchor
    }
    private var backgroundButtonPressed : () -> Void
    private var topLinkPressed : () -> Void
    private var configuration : CSBCSearchConfiguration
    
    private var navBarColor : UIColor {
        if let color = UserDefaults.standard.color(forKey: "customNavBarColor") {
            return color
        } else { return .csbcNavBarBackground }
    }
    private var searchFieldColor : UIColor {
        if let color = UserDefaults.standard.color(forKey: "customSearchFieldColor") {
            return color
        } else { return .csbcLightGreen }
    }
    private var barColor : UIColor {
        if let color = UserDefaults.standard.color(forKey: "customBarColor") {
            return color
        } else { return .csbcYellow }
    }
    
    init(loadingSymbol : UIActivityIndicatorView, tableView : UITableView, searchController : UISearchController, configuration : CSBCSearchConfiguration, backgroundButtonPressed : @escaping () -> Void, topLinkPressed : @escaping () -> Void = {}) {
        self.configuration = configuration
        self.backgroundButtonPressed = backgroundButtonPressed
        self.topLinkPressed = topLinkPressed
        super.init(frame: UIScreen.main.bounds)
        translatesAutoresizingMaskIntoConstraints = true
        backgroundColor = navBarColor
        configureNavHeaderBackground()
        configureHeader(header)
        configureBackgroundView()
        configureTopLinkBarIfNeeded()
        configureBackgroundLabel(emptyDataLabel)
        configureBackgroundButton(backgroundButton)
        configureYellowBar(bar)
        configureSearchBar(controller: searchController)
        configureTableView(tableView)
        configureLoadingSymbol(loadingSymbol)
        if let topLinkContainer = topLinkContainer {
            bringSubviewToFront(topLinkContainer)
        }
        sendSubviewToBack(header)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func configureNavHeaderBackground() {
        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false
        header.backgroundColor = navBarColor
        addSubview(header)
        addConstraints([
            header.topAnchor.constraint(equalTo: self.topAnchor),
            header.bottomAnchor.constraint(equalTo: self.safeAreaLayoutGuide.topAnchor),
            header.leadingAnchor.constraint(equalTo: self.safeAreaLayoutGuide.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: self.safeAreaLayoutGuide.trailingAnchor)
        ])
    }
    private func configureHeader(_ header : UIView) {
        header.translatesAutoresizingMaskIntoConstraints = false
        header.backgroundColor = navBarColor
        addSubview(header)
        addConstraints([
            header.topAnchor.constraint(equalTo: self.safeAreaLayoutGuide.topAnchor),
            headerHeightConstraint,
            header.leadingAnchor.constraint(equalTo: self.safeAreaLayoutGuide.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: self.safeAreaLayoutGuide.trailingAnchor)
        ])
    }
    private func configureBackgroundView() {
        let bgView = UIView()
        bgView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bgView)
        addConstraints([
            bgView.topAnchor.constraint(equalTo: header.bottomAnchor),
            bgView.bottomAnchor.constraint(equalTo: bottomAnchor),
            bgView.leadingAnchor.constraint(equalTo: leadingAnchor),
            bgView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
        bgView.backgroundColor = .csbcBackground
    }
    private func configureTopLinkBarIfNeeded() {
        guard let title = configuration.topLinkTitle else { return }
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = .csbcCardView

        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(topLinkButtonTapped), for: .touchUpInside)

        let iconView = UIImageView(image: UIImage(systemName: "calendar"))
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.tintColor = .csbcDefaultText
        iconView.contentMode = .scaleAspectFit

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.font = UIFont(name: "Gotham-Medium", size: 17) ?? UIFont.systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .csbcDefaultText

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.tintColor = .csbcGrayLabel
        chevron.contentMode = .scaleAspectFit

        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = .csbcTableSeparator

        container.addSubview(iconView)
        container.addSubview(titleLabel)
        container.addSubview(chevron)
        container.addSubview(button)
        container.addSubview(separator)
        addSubview(container)

        addConstraints([
            container.topAnchor.constraint(equalTo: header.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: leadingAnchor),
            container.trailingAnchor.constraint(equalTo: trailingAnchor),
            container.heightAnchor.constraint(equalToConstant: 50),

            iconView.leadingAnchor.constraint(equalTo: container.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -8),

            chevron.trailingAnchor.constraint(equalTo: container.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            chevron.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 14),
            chevron.heightAnchor.constraint(equalToConstant: 18),

            button.topAnchor.constraint(equalTo: container.topAnchor),
            button.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            button.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: container.trailingAnchor),

            separator.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1)
        ])

        self.topLinkContainer = container
    }
    private func configureBackgroundLabel(_ label : UILabel) {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = UIFont(name: "Gotham-BookItalic", size: 18)!
        label.numberOfLines = 0
        label.clipsToBounds = false
        label.textColor = .csbcGrayLabel
        label.text = configuration.emptyDataMessage
        addSubview(label)
        addConstraints([
            label.topAnchor.constraint(equalTo: contentTopAnchor, constant: 20),
            label.heightAnchor.constraint(equalToConstant: label.text?.height(withConstrainedWidth: frame.width - 20, font: UIFont(name: "Gotham-BookItalic", size: 18)!) ?? 30),
            label.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -10)
        ])
    }
    private func configureBackgroundButton(_ button : UIButton) {
        button.translatesAutoresizingMaskIntoConstraints = false
        addSubview(button)
        addConstraints([
            button.topAnchor.constraint(equalTo: emptyDataLabel.bottomAnchor, constant: 20),
            button.heightAnchor.constraint(equalToConstant: 30),
            button.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 10),
            button.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -10)
        ])
    }
    
    private func configureYellowBar(_ bar : UIView) {
        bar.backgroundColor = barColor
        bar.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(bar)
        header.addConstraints([
            bar.heightAnchor.constraint(equalToConstant: 8),
            bar.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: header.trailingAnchor)
        ])
    }
    private func configureSearchBar(controller : UISearchController) {
        controller.searchBar.translatesAutoresizingMaskIntoConstraints = false
        controller.searchBar.removeFromSuperview()
        header.addSubview(controller.searchBar)
        if #available(iOS 13.0, *) {
            header.addConstraints([
                controller.searchBar.bottomAnchor.constraint(equalTo: bar.topAnchor),
                controller.searchBar.leadingAnchor.constraint(equalTo: header.leadingAnchor),
                controller.searchBar.trailingAnchor.constraint(equalTo: header.trailingAnchor)
            ])
        }
        
        
        controller.searchBar.sizeToFit()
        controller.searchBar.tintColor = .white
        controller.searchBar.isTranslucent = false
        controller.searchBar.barTintColor = navBarColor
        if #available(iOS 13.0, *) {
            controller.searchBar.searchTextField.backgroundColor = searchFieldColor
            controller.searchBar.searchTextField.textColor = .white
            controller.searchBar.searchTextField.clearButtonMode = .never

        }
        
        controller.searchBar.backgroundImage = UIImage()
        controller.searchBar.clipsToBounds = true
        controller.searchBar.placeholder = configuration.searchPlaceholder
        controller.searchBar.setPlaceholder(textColor: .white)
        controller.searchBar.setSearchImage(color: .white)
    }
    private func configureTableView(_ tableView : UITableView) {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tableView)
        addConstraints([
            tableView.topAnchor.constraint(equalTo: contentTopAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor)
        ])
        tableView.allowsSelection = configuration.tappable
        tableView.backgroundColor = .clear
        bringSubviewToFront(tableView)
        
        let footer = UIView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 54))
        let button = createBackgroundButton()
        button.frame = footer.frame
        footer.addSubview(button)
        footer.backgroundColor = .csbcBackground
        tableView.tableFooterView = footer
        
    }
    private func configureLoadingSymbol(_ loadingSymbol : UIActivityIndicatorView) {
        loadingSymbol.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 13.0, *) {
            loadingSymbol.style = .large
        } else {
            loadingSymbol.style = .whiteLarge
            loadingSymbol.color = .gray
        }
        loadingSymbol.hidesWhenStopped = true
        addSubview(loadingSymbol)
        addConstraints([
            loadingSymbol.widthAnchor.constraint(equalToConstant: 50),
            loadingSymbol.heightAnchor.constraint(equalToConstant: 50),
            loadingSymbol.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingSymbol.centerXAnchor.constraint(equalTo: centerXAnchor)
        ])
        bringSubviewToFront(loadingSymbol)
        
    }
    
    func resetSearchBarUI(controller : UISearchController) {
        configureSearchBar(controller: controller)
    }
    
    private func createBackgroundButton() -> UIButton {
        let button = UIButton()
        button.titleLabel?.font = UIFont(name: "gotham", size: 18)!
        button.setTitle(configuration.backgroundButtonText, for: .normal)
        button.setTitleColor(.csbcAlwaysGray, for: .normal)
        button.addTarget(self, action: #selector(bkgButtonPressed), for: .touchUpInside)
        return button
    }
    @objc private func bkgButtonPressed() {
        self.backgroundButtonPressed()
    }
    @objc private func topLinkButtonTapped() {
        self.topLinkPressed()
    }
}

fileprivate extension UISearchBar {
    
    func setPlaceholder(textColor: UIColor) { if #available(iOS 13.0, *) {
        searchTextField.setPlaceholder(textColor: textColor)
    } }
    
    func setSearchImage(color: UIColor) {
        if #available(iOS 13.0, *) {
            guard let imageView = searchTextField.leftView as? UIImageView else { return }
            imageView.tintColor = color
            imageView.image = imageView.image?.withRenderingMode(.alwaysTemplate)
        }
        
    }
}

fileprivate extension UITextField {
    
    private class ColoredLabel: UILabel {
        private var _textColor = UIColor.lightGray
        override var textColor: UIColor! {
            set { super.textColor = _textColor }
            get { return _textColor }
        }
        
        init(_ label : UILabel, textColor : UIColor) {
            _textColor = textColor
            super.init(frame: label.frame)
            self.text = label.text
            self.font = label.font
        }
        
        required init?(coder: NSCoder) { super.init(coder: coder) }
    }
    
    
    func setPlaceholder(textColor: UIColor) {
        guard let placeholderLabel = value(forKey: "placeholderLabel") as? UILabel else { return }
        let coloredLabel = ColoredLabel(placeholderLabel, textColor: textColor)
        setValue(coloredLabel, forKey: "placeholderLabel")
    }
}
