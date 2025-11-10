//
//  AnchorInfoPopupView.swift
//  Temp
//
//  Created by Oscar Romero on 11/28/22.
//

import Foundation
import UIKit
import DropDown


public class AnchorInfoPopUpView: UIView, UITextFieldDelegate, UITextViewDelegate {
    
    var popupView = UIView(frame: CGRect.zero)
    var sessionNameLabel: UILabel!
    var sessionNameText: UITextField!
    var anchorNameLabel: UILabel!
    var anchorNameText: UITextField!
    var propertyLabel: UILabel!
    var propertyText: UITextField!
    var propertyDropDown: DropDown!
    var valueLabel: UILabel!
    var valueText: UITextField!
    var typeLabel: UILabel!
    var typeText: UITextField!
    var typeDropDown: DropDown!
    var linkLabel: UILabel!
    var linkText: UITextField!
    var linkDropDown: DropDown!
    var categoryLabel: UILabel!
    var categoryText: UITextField!
    var categoryDropDown: DropDown!
    var floorLabel: UILabel!
    var floorText: UITextField!
    var floorDropDown: DropDown!
    var addPropButton: UIButton!
    var addLinkButton: UIButton!
    var discardButton: UIButton!
    var confirmButton: UIButton!
    var propValueAlert: UIAlertController!
    var textView: UITextView!
    var suggestionsArray: [String] = []
    var viewController: AnchorInfoViewController!
    var isRootAnchor: Bool!
    
    var anchorController = AnchorController.getInstance()
    
    var isWaypoint = false
    var properties: [String: String] = [:]
    var links: [String: Float] = [:]
    var sessionAlreadyExists = false
    var priorAnchorData: AnchorData!
    var isEditing: Bool = false
    var priorAnchorName = ""
    
    // UI constants
    let BorderWidth: CGFloat = 2.0
    let height = 30.0
    let labelWidth = 120.0
    let textWidth = 175.0
    let padding = 15.0
    let plusWidth = 40.0
    let propsWidth = 120.0
    let popupWidth = 340.0
    let placeholderWaypoint = "<This field is optional>"
    

    init(viewController: AnchorInfoViewController, isRootAnchor: Bool, anchorData: AnchorData?) {
        super.init(frame: CGRect.zero)
        self.viewController = viewController
        self.sessionAlreadyExists = anchorController.sessionId != Globals.newSession
        self.priorAnchorData = anchorData
        self.isEditing = anchorData != nil
        self.isRootAnchor = isRootAnchor
        properties = isEditing ? priorAnchorData!.properties : [:]
        isWaypoint = isEditing ? priorAnchorData.type == Globals.waypointTag : false
        
        // Popup Background
        popupView.backgroundColor = UIColor.black
        popupView.layer.borderWidth = BorderWidth
        popupView.layer.masksToBounds = true
        popupView.layer.borderColor = UIColor.white.cgColor

        sessionNameLabel = createLabel(text: "Session Name:")
        sessionNameText = createTextField(value: (anchorController.sessionId != Globals.newSession ? anchorController.sessionId : ""))
        typeLabel = createLabel(text: "Anchor Type:")
        typeText = createTextField(defaultText: (self.priorAnchorData == nil ? "" : self.priorAnchorData.type), canBeEdited: true, createCustom: true)
        categoryLabel = createLabel(text: "Category:")
        categoryText = createTextField(defaultText: (self.priorAnchorData == nil ? "" : self.priorAnchorData.category), canBeEdited: true, createCustom: true)
        floorLabel = createLabel(text: "Floor:")
        floorText = createTextField(defaultText: (self.priorAnchorData == nil ? String(viewController.anchorController.currentFloor) : String(self.priorAnchorData.floor)), canBeEdited: true, createCustom: true)
        anchorNameLabel = createLabel(text: "Anchor Name:")
        anchorNameText = createTextField(defaultText: (self.priorAnchorData == nil ? "" : self.priorAnchorData.anchor), canBeEdited: true)
        
        propertyLabel = createLabel(text: "Property:")
        propertyDropDown = DropDown()
        propertyDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.propertyText.text = item
            self!.valueText.isEnabled = true
            self!.getPropertyValue()
        }
        propertyDropDown.direction = .any
        propertyText = createTextField(defaultText: "", createCustom: true)
        propertyText.addTarget(self, action:#selector(populateProperty), for: .touchDown)
        
        valueLabel = createLabel(text: "Value:")
        valueText = createTextField(defaultText: (self.priorAnchorData == nil || self.priorAnchorData.properties[Globals.AnchorProperties.description.rawValue]! == Globals.waypointTag.lowercased() ? "" : self.priorAnchorData.properties[Globals.AnchorProperties.description.rawValue]!), canBeEdited: true)
        valueText.addTarget(self, action: #selector(enterAnchorDescription), for: .touchDown)
        valueText.isEnabled = false
        
        linkLabel = createLabel(text: "Link:")
        linkText = createTextField(createCustom: true)
        addPropButton = createButton(text: "+")
        addLinkButton = createButton(text: "+")
        confirmButton = createButton(text: "OK")
        discardButton = createButton(text: "Cancel")
        typeDropDown = DropDown()
        typeDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.typeText.text = item
            self!.checkAnchorType(item, defaultText: anchorData == nil ? "" : anchorData!.anchor)
        }
        typeDropDown.direction = .any
        typeText.addTarget(self, action:#selector(populateType), for: .touchDown)
        
        categoryDropDown = DropDown()
        categoryDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.categoryText.text = item
            self!.validateCategory()
        }
        categoryDropDown.direction = .any
        categoryText.addTarget(self, action:#selector(populateCategory), for: .touchDown)
        
        floorDropDown = DropDown()
        floorDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.floorText.text = item
        }
        floorDropDown.direction = .any
        floorText.addTarget(self, action:#selector(populateFloor), for: .touchDown)
        
        linkDropDown = DropDown()
        linkDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.linkText.text = item
        }
        linkDropDown.direction = .any
        linkText.addTarget(self, action:#selector(populateLink), for: .touchDown)
        propValueAlert = createAlertController()

        popupView.addSubview(sessionNameLabel)
        popupView.addSubview(sessionNameText)
        popupView.addSubview(anchorNameLabel)
        popupView.addSubview(anchorNameText)
        popupView.addSubview(propertyLabel)
        popupView.addSubview(propertyText)
        popupView.addSubview(valueLabel)
        popupView.addSubview(valueText)
        popupView.addSubview(addPropButton)
        popupView.addSubview(typeLabel)
        popupView.addSubview(typeText)
        popupView.addSubview(categoryLabel)
        popupView.addSubview(categoryText)
        popupView.addSubview(floorLabel)
        popupView.addSubview(floorText)
        popupView.addSubview(linkLabel)
        popupView.addSubview(linkText)
        popupView.addSubview(addLinkButton)
        popupView.addSubview(confirmButton)
        popupView.addSubview(discardButton)
        addSubview(popupView)

        // PopupView constraints
        popupView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            popupView.widthAnchor.constraint(equalToConstant: popupWidth),
            popupView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            popupView.centerXAnchor.constraint(equalTo: self.centerXAnchor)
            ])

        sessionNameLabel.anchor(top: popupView.safeAreaLayoutGuide.topAnchor,
                                leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                                size: .init(width: labelWidth, height: height))

        sessionNameText.anchor(top: sessionNameLabel.topAnchor,
                               leading: sessionNameLabel.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: textWidth, height: height))
        
        typeLabel.anchor(top: sessionNameLabel.bottomAnchor,
                         leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                         bottom: nil,
                         trailing: nil,
                         padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                         size: .init(width: labelWidth, height: height))
        
        typeText.anchor(top: typeLabel.topAnchor,
                        leading: typeLabel.trailingAnchor,
                        bottom: nil,
                        trailing: nil,
                        padding: .init(top: 0, left: padding, bottom: 0, right: 0),
                        size: .init(width: textWidth, height: height))
        
        categoryLabel.anchor(top: typeLabel.bottomAnchor,
                                leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                                size: .init(width: labelWidth, height: height))

        categoryText.anchor(top: categoryLabel.topAnchor,
                               leading: categoryLabel.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: textWidth, height: height))
        
        floorLabel.anchor(top: categoryLabel.bottomAnchor,
                                leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                                size: .init(width: labelWidth, height: height))

        floorText.anchor(top: floorLabel.topAnchor,
                               leading: floorLabel.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: textWidth, height: height))
        
        anchorNameLabel.anchor(top: floorLabel.bottomAnchor,
                                leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                                size: .init(width: labelWidth, height: height))

        anchorNameText.anchor(top: anchorNameLabel.topAnchor,
                               leading: anchorNameLabel.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: textWidth, height: height))
        
        linkLabel.anchor(top: anchorNameLabel.bottomAnchor,
                         leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                         bottom: nil,
                         trailing: nil,
                         padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                         size: .init(width: labelWidth, height: height))
        
        linkText.anchor(top: linkLabel.topAnchor,
                        leading: linkLabel.trailingAnchor,
                        bottom: nil,
                        trailing: nil,
                        padding: .init(top: 0, left: padding, bottom: 0, right: 0),
                        size: .init(width: propsWidth, height: height))
        
        addLinkButton.anchor(top: linkText.topAnchor,
                               leading: linkText.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: plusWidth, height: height))
        
        propertyLabel.anchor(top: linkLabel.bottomAnchor,
                                leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: padding, left: padding, bottom: 0, right: 0),
                                size: .init(width: labelWidth, height: height))

        valueLabel.anchor(top: propertyLabel.topAnchor,
                                leading: propertyLabel.trailingAnchor,
                                bottom: nil,
                                trailing: nil,
                                padding: .init(top: 0, left: padding, bottom: 0, right: 0),
                                size: .init(width: propsWidth, height: height))
        
        propertyText.anchor(top: propertyLabel.bottomAnchor,
                            leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 5, left: padding, bottom: 0, right: padding),
                               size: .init(width: labelWidth, height: height))
        
        valueText.anchor(top: propertyText.topAnchor,
                               leading: propertyText.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: 0),
                               size: .init(width: propsWidth, height: height))
        
        addPropButton.anchor(top: valueText.topAnchor,
                               leading: valueText.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: padding, bottom: 0, right: padding),
                               size: .init(width: plusWidth, height: height))
        
        let paddingButton = (popupWidth - (labelWidth*2)) / 3
        discardButton.anchor(top: propertyText.bottomAnchor,
                               leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                               bottom: popupView.bottomAnchor,
                               trailing: nil,
                               padding: .init(top: padding*2, left: paddingButton, bottom: padding, right: 0),
                               size: .init(width: labelWidth, height: height))
        
        confirmButton.anchor(top: discardButton.topAnchor,
                               leading: discardButton.trailingAnchor,
                               bottom: nil,
                               trailing: nil,
                               padding: .init(top: 0, left: paddingButton, bottom: 0, right: paddingButton),
                               size: .init(width: labelWidth, height: height))
                
        if (isEditing) {
            priorAnchorName = anchorData!.anchor!
            checkAnchorType(anchorData!.type, defaultText: anchorData == nil ? "" : anchorData!.anchor)
            viewController.setAnchorId(anchorData!.anchorId)
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }


    func createLabel(text: String) -> UILabel {
        let label = UILabel(frame: CGRect.zero)
        label.text = text
        label.textColor = UIColor.white
        label.layer.masksToBounds = true
        label.adjustsFontSizeToFitWidth = true
        label.clipsToBounds = true
        label.numberOfLines = 1
        label.textAlignment = .left
        return label
    }

    func createTextField(value: String = "",
                         defaultText: String = "",
                         canBeEdited: Bool = false,
                         createCustom: Bool = false) -> UITextField {
        let text = createCustom ? CustomUITextField(frame: CGRect.zero) : UITextField(frame: CGRect.zero)
        text.backgroundColor = UIColor.white
        text.textColor = UIColor.black
        text.textAlignment = .left
        text.borderStyle = UITextField.BorderStyle.bezel
        if (!value.isEmpty) {
            text.text = value
            text.isUserInteractionEnabled = canBeEdited
            text.backgroundColor = UIColor.lightGray
            text.textColor = UIColor.white
        } else if (!defaultText.isEmpty){
            text.text = defaultText
        } else {
            text.text = ""
        }
        text.delegate = self
        return text
    }

    func createButton(text: String) -> UIButton{
        let button = UIButton(frame: CGRect.zero)
        button.setTitle(text, for: .normal)
        button.setTitleColor(UIColor.white, for: .normal)
        button.backgroundColor = .systemGreen
        button.addTarget(self, action:#selector(buttonClicked(_:)), for: .touchDown)
        return button
    }
    
    // Delegate
    public func textFieldDidEndEditing(_ textField: UITextField) {
        textField.text = textField.text!.trimmingCharacters(in: CharacterSet.whitespaces)
    }


    @objc func buttonClicked(_ sender: AnyObject?) {
        
        switch sender as! UIButton {
        case confirmButton:
            viewController.validateOperation(sessionName: sessionNameText.text!,
                                             anchorName: anchorNameText.text!,
                                             anchorType: typeText.text!,
                                             category: categoryText.text!,
                                             floor: floorText.text!,
                                             properties: properties,
                                             links: links,
                                             isWaypoint: isWaypoint,
                                             sessionAlreadyExists: sessionAlreadyExists)
            break
        case discardButton:
            if (!isEditing) {
                /// a temporary cloud anchor has been created previously,
                /// so we need to remove it now that the operation has been reversed
                viewController.deleteTemporaryAnchor()
            }
            viewController.dismissView()
            break
        case addPropButton:
            addProperty()
            break
        case addLinkButton:
            if (!links.keys.contains(linkText.text!) && !linkText.text!.isEmpty && linkDropDown.dataSource.contains(linkText.text!)) {
                links[linkText.text!] = viewController.getLinkDistance(linkText.text!)
                linkText.text = ""
            }
            break
        default:
            return
        }
    }
    
    @objc func populateLink(){
        populate(dropdown: linkDropDown, textField: linkText, dataSource: viewController.getAnchorsByDistance())
    }
        
    @objc func populateType(){
        populate(dropdown: typeDropDown, textField: typeText, dataSource: [Globals.waypointTag, Globals.poiTag])
    }
    
    @objc func populateProperty() {
        let datasource = isWaypoint ? [Globals.AnchorProperties.movingCloser.rawValue,
                                       Globals.AnchorProperties.movingAway.rawValue,
                                       Globals.AnchorProperties.description.rawValue] :
                                    [Globals.AnchorProperties.description.rawValue]
        populate(dropdown: propertyDropDown, textField: propertyText, dataSource: datasource)
    }
    
    @objc func populateCategory() {
        let datasource = isWaypoint ? Globals.WaypointCategory.allCases.map({ $0.rawValue }) :
                                        Globals.PoICategory.allCases.map({ $0.rawValue })
        populate(dropdown: categoryDropDown, textField: categoryText, dataSource: datasource)
    }
    
    
    @objc func populateFloor() {
        let datasource = ["1.0", "1.5", "2.0", "2.5", "3.0", "3.5", "4.0", "4.5", "5."]
        populate(dropdown: floorDropDown, textField: floorText, dataSource: datasource)
    }
    
    func addProperty(cleanup: Bool=true){
        if (!propertyText.text!.isEmpty && !valueText.text!.isEmpty){
            properties[propertyText.text!] = valueText.text!
            if (cleanup) {
                propertyText.text = ""
                valueText.text = ""
            }
        }
    }
    
    func populate(dropdown: DropDown, textField: UITextField, dataSource: [String]){
        dropdown.dataSource = dataSource
        dropdown.anchorView = textField
        dropdown.bottomOffset = CGPoint(x: 0, y: textField.frame.size.height)
        dropdown.show()
    }
    
    func checkAnchorType(_ type: String, defaultText: String="") {
        let priorIsWaypoint = isWaypoint
        isWaypoint = type == Globals.waypointTag
        //propertyText.isHidden = isWaypoint
        //propertyLabel.isHidden = isWaypoint
        //valueLabel.isHidden = isWaypoint
        //valueText.isHidden = isWaypoint
        //addPropButton.isHidden = isWaypoint
        if (isWaypoint) {
            if (isEditing) { anchorNameText.text = defaultText }
            else { anchorNameText.text = "Waypoint\(anchorController.categoryCounters[Globals.WaypointCategory.standard.rawValue]!)" }
        } else {
            anchorNameText.text = defaultText.starts(with: Globals.waypointTag) ? "" : defaultText
        }
        if (isRootAnchor){
            linkText.isEnabled = !isRootAnchor
            linkText.text = "<no link>"
            addLinkButton.isEnabled = !isRootAnchor
            linkDropDown.isHidden = !isRootAnchor
        }
        if (priorIsWaypoint != isWaypoint) {
            properties.removeAll()
            propertyText.text = ""
            valueText.text = ""
        }
    }
    
    func getPropertyValue() {
        valueText.text = properties[propertyText.text!, default: ""]
    }
    
    func createAlertController() -> UIAlertController {
        // Create the alert controller
        let alertController = UIAlertController(title: "Description of the Anchor", message: nil, preferredStyle: .alert)
                
        // Create the text view
        textView = UITextView(frame: CGRect(x: 10, y: 50, width: 250, height: 80))
        textView.backgroundColor = UIColor.white
        textView.font = UIFont.systemFont(ofSize: 16)
        textView.layer.cornerRadius = 5
        textView.layer.borderWidth = 1
        textView.layer.borderColor = UIColor.gray.cgColor

        // Add the text view as a subview to the alert controller's view hierarchy
        alertController.view.addSubview(textView)
                
        // Add a "Cancel" button to the alert controller
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        
        // Center the text view vertically within the alert controller
        let textViewHeight = NSLayoutConstraint(item: textView!,
                                                 attribute: .height,
                                                 relatedBy: .equal,
                                                 toItem: nil,
                                                 attribute: .notAnAttribute,
                                                 multiplier: 1,
                                                 constant: 80)
        let textViewCenterY = NSLayoutConstraint(item: textView!,
                                                  attribute: .centerY,
                                                  relatedBy: .equal,
                                                  toItem: alertController.view,
                                                  attribute: .centerY,
                                                  multiplier: 1,
                                                  constant: 0)
        alertController.view.addConstraint(textViewHeight)
        alertController.view.addConstraint(textViewCenterY)
    

        let submitAction = UIAlertAction(title: "OK", style: .default) { [self, unowned alertController] _ in
            let value = textView.text!
            var shouldAddProp = false
            if (value != placeholderWaypoint) { // && value != placeholderPoI
                valueText.text = value
                shouldAddProp = true
            } else if (value.isEmpty && isWaypoint) {
                valueText.text = Globals.waypointTag.lowercased()
                shouldAddProp = true
            }
            if (shouldAddProp) {
                addProperty(cleanup: false)
            }
        }
        alertController.addAction(submitAction)
        textView.delegate = self
        
        return alertController
    }
    
    // delegates
    public func textViewDidBeginEditing(_ textView: UITextView) {
        if textView.textColor == UIColor.lightGray {
            textView.textColor = UIColor.black
            if ([placeholderWaypoint].contains(textView.text)) { //, placeholderPoI
                textView.text = nil
            }
        }
    }

    public func textViewDidEndEditing(_ textView: UITextView) {
//        if textView.text.isEmpty {
//            textView.text = isWaypoint ? placeholderWaypoint : placeholderPoI
//            textView.textColor = UIColor.lightGray
//        }
    }
    
    @objc func enterAnchorDescription() {
        // Set the placeholder text and attributes
        var text = valueText.text != nil && !valueText.text!.isEmpty
            ? valueText.text!
            : isWaypoint
            ? placeholderWaypoint
            : anchorNameText.text! // placeholderPoI
        var split = text.components(separatedBy: " ")
        if (split.last!.isNumber) {
            split.removeLast()
            text = split.joined(separator: " ")
        }
        textView.text = text
        textView.textColor = UIColor.lightGray
        viewController.present(propValueAlert, animated: true, completion: nil)
    }
        
    
    func validateCategory() {
        anchorNameText.text = viewController.validateCategory(categoryText.text!)
    }
}



class CustomUITextField: UITextField {
    
    // prevent keyboard appearing
    // source: https://stackoverflow.com/questions/45560653/prevent-keyboard-from-appearing-when-tapping-on-uitextfield
    override init(frame: CGRect) {
        super.init(frame: frame)
        inputView = UIView()
        inputAccessoryView = UIView()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    /// disable pasteboard operations (Select, Select All, etc...)
    /// source: https://stackoverflow.com/questions/29596043/how-to-disable-pasting-in-a-textfield-in-swift#:~:text=Go%20to%20your%20storyboard,Change%20the%20class%20to%20CustomUITextField
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(UIResponderStandardEditActions.paste(_:)) {
            return false
        }
        return super.canPerformAction(action, withSender: sender)
    }
}
