//
//  GlobalSettingsView.swift
//  prototype3
//
//  Created by Oscar Romero on 3/10/23.
//

import Foundation
import DropDown


struct Option {
    var name: String
    var comp: UIView
    var label: UILabel
}


public class GlobalSettingsView: UIView {
    let popupView = UIView(frame: CGRect.zero)
    var distText: UITextField!
    var distDropDown: DropDown!
    var searchModeText: UITextField!
    var searchModeDropDown: DropDown!
    var expConditionText: UITextField!
    var expConditionDropDown: DropDown!
    var convModelText: UITextField!
    var convModelDropDown: DropDown!
    var options = [Option]()
    var okButton: UIButton!
    let BorderWidth: CGFloat = 2.0
    let paddingLR: CGFloat = 15
    let paddingTB: CGFloat = 20
    let height: CGFloat = 30
    let width: CGFloat = 200
    let color = UIColor(red: 93/255, green: 168/255, blue: 1, alpha: 1.0)
    let colorOff = UIColor(red: 104/255, green: 104/255, blue: 104/255, alpha: 1.0)
    var popupController: GlobalSettingsViewController!
    
    
    init(popupController: GlobalSettingsViewController!) {
        super.init(frame: CGRect.zero)
        self.popupController = popupController
        
        // Popup Background
        popupView.backgroundColor = UIColor(red: 38/255, green: 38/255, blue: 38/255, alpha: 1.0) //UIColor.darkGray
        popupView.layer.borderWidth = BorderWidth
        popupView.layer.masksToBounds = true
        //popupView.layer.borderColor = UIColor.blue.cgColor
        
        options = [Option(name: "unitsOfDistance",
                          comp: createDropDown(Globals.prefUnit.rawValue),
                          label: createLabel(title: "Units of distance")),
                   Option(name: "searchMode",
                          comp: createDropDownMode(Globals.searchMode.rawValue),
                          label: createLabel(title: "Search Mode")),
                   Option(name: "numAnchors",
                          comp: createTextField(String(Globals.numAnchorsToDiscover)),
                          label: createLabel(title: "Anchors per batch")),
                   Option(name: "discoveryRadius",
                          comp: createTextField(String(Globals.discoveryRadius.value)),
                          label: createLabel(title: "Discovery radius")),
                   Option(name: "lowerBoundAngle",
                          comp: createTextField(String(Globals.lowerBoundAngle)),
                          label: createLabel(title: "Lower bound angle")),
                   Option(name: "experimentalCondition",
                          comp: createDropDownExpCond(Globals.experimentalCondition),
                          label: createLabel(title: "Exp. Condition")),
                   Option(name: "convModel",
                          comp: createDropDownConvModel(Globals.convModel),
                          label: createLabel(title: "Conv. model")),
                   Option(name: "enableObjectDetection",
                          comp: createSwitch(Globals.enableObjectDetection),
                          label: createLabel(title: "Enable obj. detec.")),
                   Option(name: "shouldPauseDetection",
                          comp: createSwitch(Globals.shouldPauseDetection),
                          label: createLabel(title: "Tap to pause detec.")),
                   Option(name: "shouldRenderNavPath",
                          comp: createSwitch(Globals.shouldRenderNavPath),
                          label: createLabel(title: "Render nav path")),
                   Option(name: "shouldUseSlightRotation",
                          comp: createSwitch(Globals.shouldUseSlightRotation),
                          label: createLabel(title: "Slight rotation")),
                   Option(name: "shouldUseAudioFeedbackNav",
                          comp: createSwitch(Globals.shouldUseAudioFeedbackNav),
                          label: createLabel(title: "Audio feedback")),
                   Option(name: "shouldRunDiagnostics",
                          comp: createSwitch(Globals.shouldRunDiagnostics),
                          label: createLabel(title: "Run diagnostics")),
                   Option(name: "shouldEnableTransit",
                          comp: createSwitch(Globals.shouldEnableTransit),
                          label: createLabel(title: "Enable transit"))//,
//                   Option(name: "shouldShowErrorAlerts",
//                          comp: createSwitch(Globals.shouldShowErrorAlerts),
//                          label: createLabel(title: "Show error alerts"))//,
//                   Option(name: "shouldUseSilenceToStopRecognition",
//                          comp: createSwitch(Globals.shouldUseSilenceToStopRecognition),
//                          label: createLabel(title: "Silence recognition"))
        ]
        
        let titleLabel = createLabel(title: "Global Settings")
        okButton = createButton(title: "OK")
        addSubview(popupView)
                
        // PopupView constraints
        popupView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            popupView.widthAnchor.constraint(equalToConstant: 300),
            popupView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            popupView.centerXAnchor.constraint(equalTo: self.centerXAnchor)
            ])
        
        // title constraints
        titleLabel.anchor(top: popupView.safeAreaLayoutGuide.topAnchor,
                          leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                          bottom: nil,
                          trailing: nil,
                          padding: .init(top: paddingTB, left: 100, bottom: 0, right: 0),
                          size: .init(width: 0, height: height))
                
        var priorComponent: UILabel = titleLabel
        options.forEach {
            // label
            $0.label.anchor(top: priorComponent.bottomAnchor,
                            leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                            bottom: nil,
                            trailing: nil,
                            padding: .init(top: paddingLR, left: paddingLR, bottom: 0, right: 0),
                            size: .init(width: width, height: height))
            // switch
            $0.comp.anchor(top: $0.label.topAnchor,
                           leading: $0.label.trailingAnchor,
                           bottom: nil,
                           trailing: nil,
                           padding: .init(top: 0, left: 0, bottom: 0, right: 0),
                           size: .init(width: 0, height: height))
            priorComponent = $0.label
        }
        
        // okButton constraints
        okButton.anchor(top: priorComponent.bottomAnchor,
                        leading: popupView.safeAreaLayoutGuide.leadingAnchor,
                        bottom: popupView.safeAreaLayoutGuide.bottomAnchor,
                        trailing: popupView.safeAreaLayoutGuide.trailingAnchor,
                        padding: .init(top: paddingTB, left: 90, bottom: paddingTB, right: 90),
                        size: .init(width: 0, height: height))
    }
    
    func createLabel(title: String) -> UILabel {
        let label = UILabel(frame: CGRect.zero)
        label.text = title
        label.textColor = UIColor.white
        label.layer.masksToBounds = true
        label.adjustsFontSizeToFitWidth = true
        label.clipsToBounds = true
        label.numberOfLines = 1
        label.textAlignment = .left
        popupView.addSubview(label)
        return label
    }
    
    func createButton(title: String) -> UIButton {
        let button = UIButton(frame: CGRect.zero)
        button.setTitleColor(UIColor.white, for: .normal)
        button.backgroundColor = color
        button.layer.cornerRadius = 10
        button.setTitle(title, for: .normal)
        button.addTarget(self, action:#selector(buttonClicked(_:)), for: .touchDown)
        button.layer.cornerCurve = .continuous
        button.contentEdgeInsets = UIEdgeInsets(
          top: 10,
          left: 20,
          bottom: 10,
          right: 20
        )
        popupView.addSubview(button)
        return button
    }
    
    func createSwitch(_ switchStatus: Bool) -> UISwitch {
        let switchButton = UISwitch(frame: CGRect.zero)
        switchButton.addTarget(self, action: #selector(self.switchStateDidChange(_:)), for: .valueChanged)
        switchButton.setOn(switchStatus, animated: false)
        switchButton.onTintColor = color
        switchButton.tintColor = colorOff
        switchButton.thumbTintColor = UIColor.white
        switchButton.backgroundColor = colorOff
        switchButton.layer.cornerRadius = 16
        popupView.addSubview(switchButton)
        return switchButton
    }
    
    func createTextField(_ value: String) -> UITextField {
        let text = UITextField(frame: CGRect.zero)
        text.backgroundColor = colorOff
        text.textColor = UIColor.white
        text.textAlignment = .left
        text.borderStyle = UITextField.BorderStyle.bezel
        text.text = value
        popupView.addSubview(text)
        return text
    }
    
    func createDropDownMode(_ searchMode: String) -> UIView {
        searchModeDropDown = DropDown()
        searchModeText = createTextField(searchMode)
        searchModeDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.searchModeText.text = item
            self!.searchModeText.endEditing(true)
        }
        searchModeDropDown.direction = .any
        searchModeText.addTarget(self, action:#selector(populateSearchMode), for: .touchDown)
        return searchModeText
    }
    
    @objc func populateSearchMode(){
        searchModeDropDown.dataSource = Globals.SearchMode.allCases.map{ $0.rawValue }
        searchModeDropDown.anchorView = searchModeText
        searchModeDropDown.bottomOffset = CGPoint(x: 0, y: searchModeText.frame.size.height)
        searchModeDropDown.show()
    }
    
    func createDropDownExpCond(_ cond: String) -> UIView {
        expConditionDropDown = DropDown()
        expConditionText = createTextField(cond)
        expConditionDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.expConditionText.text = item
            self!.expConditionText.endEditing(true)
        }
        expConditionDropDown.direction = .any
        expConditionText.addTarget(self, action:#selector(populateExpCondition), for: .touchDown)
        return expConditionText
    }
    
    func createDropDownConvModel(_ cm: Globals.ConversationalModel) -> UIView {
        convModelDropDown = DropDown()
        convModelText = createTextField(cm.rawValue)
        convModelDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.convModelText.text = item
            self!.convModelText.endEditing(true)
        }
        convModelDropDown.direction = .any
        convModelText.addTarget(self, action:#selector(populateConvModel), for: .touchDown)
        return convModelText
    }
    
    @objc func populateExpCondition(){
        expConditionDropDown.dataSource = Globals.ExpCondition.allCases.map{ $0.rawValue }
        expConditionDropDown.anchorView = expConditionText
        expConditionDropDown.bottomOffset = CGPoint(x: 0, y: expConditionText.frame.size.height)
        expConditionDropDown.show()
    }
    
    @objc func populateConvModel(){
        convModelDropDown.dataSource = Globals.ConversationalModel.allCases.map{ $0.rawValue }
        convModelDropDown.anchorView = convModelText
        convModelDropDown.bottomOffset = CGPoint(x: 0, y: convModelText.frame.size.height)
        convModelDropDown.show()
    }
    
    func createDropDown(_ distUnits: String) -> UIView {
        distDropDown = DropDown()
        distText = createTextField(distUnits)
        distDropDown.selectionAction = { [weak self] (index: Int, item: String) in
            guard let _ = self else { return }
            self!.distText.text = item
            self!.distText.endEditing(true)
        }
        distDropDown.direction = .any
        distText.addTarget(self, action:#selector(populate), for: .touchDown)
        return distText
    }
    
    @objc func populate(){
        distDropDown.dataSource = Globals.DistUnitEnum.allCases.map{ $0.rawValue }
        distDropDown.anchorView = distText
        distDropDown.bottomOffset = CGPoint(x: 0, y: distText.frame.size.height)
        distDropDown.show()
    }
    
    @objc func buttonClicked(_ sender: AnyObject?) {
        if sender === okButton {
            for opt in options {
                switch opt.name {
                case "enableObjectDetection":
                    Globals.enableObjectDetection = (opt.comp as! UISwitch).isOn
                    break
                
                case "shouldPauseDetection":
                    Globals.shouldPauseDetection = (opt.comp as! UISwitch).isOn
                    
                    break
                    
                case "shouldRenderNavPath":
                    Globals.shouldRenderNavPath = (opt.comp as! UISwitch).isOn
                    break
                
                case "shouldUseSlightRotation":
                    Globals.shouldUseSlightRotation = (opt.comp as! UISwitch).isOn                    
                    break
                
                case "shouldUseAudioFeedbackNav":
                    Globals.shouldUseAudioFeedbackNav = (opt.comp as! UISwitch).isOn
                    break
                    
                case "numAnchors":
                    Globals.numAnchorsToDiscover = (Int((opt.comp as! UITextField).text ?? "\(Globals.numAnchorsToDiscover)"))!
                    break
                    
                case "experimentalCondition":
                    let opt1 = (opt.comp as! UITextField).text!
                    if (opt1 == "OD") { // object detection
                        Globals.conditionODonSAoff = true
                        Globals.conditionODoffSAon = false
                        Globals.conditionODonSAon = false
                        Globals.experimentalCondition = Globals.ExpCondition.OD.rawValue
                    } else if (opt1 == "SA") { // spatial anchors
                        Globals.conditionODonSAoff = false
                        Globals.conditionODoffSAon = true
                        Globals.conditionODonSAon = false
                        Globals.experimentalCondition = Globals.ExpCondition.SA.rawValue
                    } else if (opt1 == "OD+SA") { // object detection
                        Globals.conditionODonSAoff = false
                        Globals.conditionODoffSAon = false
                        Globals.conditionODonSAon = true
                        Globals.experimentalCondition = Globals.ExpCondition.OD_SA.rawValue
                    }
                    Globals.setAllAnchorsToRef = true
                    break
                    
                case "convModel":
                    let opt1 = (opt.comp as! UITextField).text!
                    if (opt1 == Globals.ConversationalModel.local.rawValue) {
                        Globals.convModel = Globals.ConversationalModel.local
                    } else if (opt1 == Globals.ConversationalModel.gpt2.rawValue) {
                        Globals.convModel = Globals.ConversationalModel.gpt2
                    } else if (opt1 == Globals.ConversationalModel.llama2.rawValue) {
                        Globals.convModel = Globals.ConversationalModel.llama2
                    }
                    break
                    
                case "searchMode":
                    switch ((opt.comp as! UITextField).text!) {
                    case Globals.SearchMode.discovery.rawValue:
                        Globals.searchMode = Globals.SearchMode.discovery
                    case Globals.SearchMode.nearby.rawValue:
                        Globals.searchMode = Globals.SearchMode.nearby
                    case Globals.SearchMode.batch.rawValue:
                        Globals.searchMode = Globals.SearchMode.batch
                    default:
                        break
                    }
                    break
                    
                case "discoveryRadius":
                    Globals.discoveryRadius = DistUnit(value: (Float((opt.comp as! UITextField).text!) ?? Globals.discoveryRadius.value), unit: .meters)
                    break
                    
                case "lowerBoundAngle":
                    Globals.lowerBoundAngle = Float((opt.comp as! UITextField).text!) ?? Globals.lowerBoundAngle
                    break
                    
                case "shouldRunDiagnostics":
                    Globals.shouldRunDiagnostics = (opt.comp as! UISwitch).isOn
                    break
                    
                case "shouldEnableTransit":
                    Globals.shouldEnableTransit = (opt.comp as! UISwitch).isOn
                    break
                    
                case "shouldUseSilenceToStopRecognition":
                    Globals.shouldUseSilenceToStopRecognition = (opt.comp as! UISwitch).isOn
                    break
                    
                default:
                    break
                }
            }
            popupController.dismissView()
        }
    }
    
    @objc func switchStateDidChange(_ sender: UISwitch!){
        // not needed now
    }
    
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
}
