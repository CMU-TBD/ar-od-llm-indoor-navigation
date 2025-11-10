//
//  MainMenuViewController.swift
//  prototype3
//
//  Created by Oscar Romero on 5/20/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import UIKit
import DropDown


class MainMenuViewController: UIViewController{
        
    let dropDown = DropDown()
    var anchorController = AnchorController.getInstance()
    
    @IBOutlet var loadSessionButton: CustomButton!
    @IBOutlet var instrumentationButton: CustomButton!
    @IBOutlet var wayfindingButton: CustomButton!
    @IBOutlet weak var settingsButton: UIButton!
    
    @IBOutlet var buttons: [CustomButton]!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        for button in buttons {
            let color: UIColor = button.backgroundColor!
            button.setBackgroundColor(color, for: .normal)
            button.setBackgroundColor(color.withAlphaComponent(0.3), for: .disabled)
            button.isEnabled = false
        }        
        settingsButton.addTarget(self, action:#selector(didTapSettings), for: .touchDown)
        settingsButton.setTitleColor(UIColor(red: 63/255, green: 141/255, blue: 1, alpha: 1),for: .normal)
        
        do {
            try WiFiConnection.getInstance(controller: self)            
        } catch let error {
            GUIHelper.showAlert(message: "Mic is not working. \(error)",
                                controller: self)
        }
        anchorController.controller = self
        
        
        // TODO: uncomment to print out the log file:
        //if let lines = CustomLogger.getInstance().read(){ lines.forEach({ print($0) }) }
    }
    
    @objc func didTapSettings() {
        let expViewController = GlobalSettingsViewController()
        self.present(expViewController, animated: true, completion: nil)
    }
      
    override func viewDidLayoutSubviews() {
        // this is called when the view is updated, changed, rotated, etc.
        super.viewDidLayoutSubviews()
    }
    
    public func prepareToPresent() {
        self.loadSessionButton.setTitle("Select a Session", for: .normal) //self.anchorController.sessionId
        self.instrumentationButton.isEnabled = false
        self.wayfindingButton.isEnabled = false
    }
    
    
    @IBAction func tapChooseMenuItem(_ sender: UIButton) {
        var rootAnchors: [String] = []
        anchorController.reset()

        utilQueue.async {
            rootAnchors = [Globals.newSession] + self.anchorController.loadAnchors()
            if (!rootAnchors.isEmpty && rootAnchors[0].starts(with: "Deprecated version")){
                GUIHelper.showAlert(message: rootAnchors[0], controller: self)
                rootAnchors.removeAll()
            }

            uiQueue.async {
                self.dropDown.dataSource = rootAnchors
                self.dropDown.anchorView = sender
                self.dropDown.bottomOffset = CGPoint(x: 0, y: sender.frame.size.height)
                self.dropDown.show()
                self.dropDown.selectionAction = { [weak self] (index: Int, item: String) in
                    guard let _ = self else { return }
                    let session = String(item.split(separator: "[")[0]).trimmingCharacters(in: .whitespacesAndNewlines)
                    sender.setTitle(session, for: .normal)
                    self!.instrumentationButton.isEnabled = true
                    if (session != Globals.newSession){
                        self!.wayfindingButton.isEnabled = true
                    }
                    utilQueue.async {
                        self!.anchorController.loadSession(session)
                    }
                }
            }
        }
    }
    
    
    @IBAction func openInstrumentation(_ sender: UIButton) {
        let instrumentationVC = self.storyboard?.instantiateViewController(withIdentifier: "InstrumentationVC") as! InstrumentationViewController
        instrumentationVC.isModalInPresentation = true
        self.present(instrumentationVC, animated: true, completion: {
            instrumentationVC.setMainVC(mainVC: self)
        })
    }
        
    @IBAction func openWayfindingStandard(_ sender: UIButton) {
        let wayfindingStandard = self.storyboard?.instantiateViewController(withIdentifier: "WayfindingStandardVC") as! WayfindingViewController
        wayfindingStandard.isModalInPresentation = true // to avoid swipping down the screen
        self.present(wayfindingStandard, animated: true, completion: {
            wayfindingStandard.setMainVC(mainVC: self)
        })
    }
}
