//
//  GlobalSettingsViewController.swift
//  prototype3
//
//  Created by Oscar Romero on 3/10/23.
//

import Foundation


class GlobalSettingsViewController: UIViewController  {
    var settings: GlobalSettingsView!
        
    init(){
        super.init(nibName: nil, bundle: nil)
        modalTransitionStyle = .crossDissolve
        modalPresentationStyle = .overFullScreen
                
        settings = GlobalSettingsView(popupController: self)
        view = settings
        self.hideKeyboardWhenTappedAround()
    }
    
    func convertUnits(_ units: String) {
        switch units {
        case Globals.DistUnitEnum.meters.rawValue:
            Globals.prefUnit = Globals.DistUnitEnum.meters
            break
        
        case Globals.DistUnitEnum.feet.rawValue:
            Globals.prefUnit = Globals.DistUnitEnum.feet
            break
            
        case Globals.DistUnitEnum.steps.rawValue:
            Globals.prefUnit = Globals.DistUnitEnum.steps
            break
            
        default:
            break
        }                
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func dismissView() {
        self.dismiss(animated: true, completion: nil)
    }
}
