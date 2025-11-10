//
//  GUIHelper.swift
//  prototype3
//
//  Created by Oscar Romero on 12/2/22.
//

import Foundation
import SwiftUI

// This helper abstracts away some of the GUI logic

public class GUIHelper {
    public static func showAlert(message: String, controller: UIViewController){
        uiQueue.async {
            let dialogMessage = UIAlertController(title: "Alert", message: message, preferredStyle: .alert)
            let ok = UIAlertAction(title: "OK", style: .default, handler: { (action) -> Void in
                // do nothing
            })
            dialogMessage.addAction(ok)
            controller.present(dialogMessage, animated: true, completion: nil)
        }
    }
}

/// This extension allows designing GUI layouts easily and safely (no constraint conflicts)
/// https://www.youtube.com/watch?v=iqpAP7s3b-8&ab_channel=LetsBuildThatApp
extension UIView {
    func anchor(top: NSLayoutYAxisAnchor?,
                    leading:NSLayoutXAxisAnchor?,
                    bottom: NSLayoutYAxisAnchor?,
                    trailing: NSLayoutXAxisAnchor?,
                    padding: UIEdgeInsets = .zero,
                    size: CGSize = .zero) {

        translatesAutoresizingMaskIntoConstraints = false

        if let top = top { topAnchor.constraint(equalTo: top, constant: padding.top).isActive = true }
        if let leading = leading { leadingAnchor.constraint(equalTo: leading, constant: padding.left).isActive = true }
        if let bottom = bottom { bottomAnchor.constraint(equalTo: bottom, constant: -padding.bottom).isActive = true }
        if let trailing = trailing { trailingAnchor.constraint(equalTo: trailing, constant: -padding.right).isActive = true }

        if size.width != 0 {
            widthAnchor.constraint(equalToConstant: size.width).isActive = true
        }

        if size.height != 0 {
            heightAnchor.constraint(equalToConstant: size.height).isActive = true
        }
    }
}


// It allows to draw lines between anchors as cylinders
// source: https://stackoverflow.com/questions/58470229/how-to-draw-a-line-between-two-points-in-scenekit
extension SCNGeometry {

    class func cylinderLine(from: SCNVector3, to: SCNVector3, segments: Int) -> SCNNode {

        let x1 = from.x
        let x2 = to.x
        let y1 = from.y
        let y2 = to.y
        let z1 = from.z
        let z2 = to.z

        let distance =  sqrtf( (x2-x1) * (x2-x1) +
                               (y2-y1) * (y2-y1) +
                               (z2-z1) * (z2-z1) )

        let cylinder = SCNCylinder(radius: 0.005, height: CGFloat(distance))

        cylinder.radialSegmentCount = segments
        cylinder.firstMaterial?.diffuse.contents = UIColor.green

        let lineNode = SCNNode(geometry: cylinder)
        lineNode.position = SCNVector3(x: (from.x + to.x) / 2,
                                       y: (from.y + to.y) / 2,
                                       z: (from.z + to.z) / 2)
        lineNode.eulerAngles = SCNVector3(Float.pi / 2,
                                          acos((to.z-from.z)/distance),
                                          atan2((to.y-from.y),(to.x-from.x)))
        return lineNode
    }

}

extension CGRect {
    /// Returns a `Bool` indicating whether the rectangle's values are valid`.
    func isValid() -> Bool {
        return !(origin.x.isNaN || origin.y.isNaN || width.isNaN || height.isNaN || width < 0 || height < 0)
    }
}

extension UIViewController {
    func hideKeyboardWhenTappedAround() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(UIViewController.dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }
    
    @objc func dismissKeyboard() {
        view.endEditing(true)
    }
}


/// source: https://brontoxx.medium.com/proper-way-to-set-uibutton-background-color-for-disabled-state-15d4c6482bd
class CustomButton: UIButton {
    enum ButtonState {
        case normal
        case disabled
    }
        
    private var isInitialized = false
    private var disabledTitle: String?
    private var defaultTitle: String?
    private var disabledBackgroundColor: UIColor?
    private var defaultBackgroundColor: UIColor? {
        didSet {
            backgroundColor = defaultBackgroundColor
        }
    }
        
    override var isEnabled: Bool {
        didSet {
            if isEnabled {
                if let color = defaultBackgroundColor {
                    self.backgroundColor = color
                }
            }
            else {
                if let color = disabledBackgroundColor {
                    self.backgroundColor = color
                }
            }
            if (!isInitialized) {
                if let title = defaultTitle {
                    setTitle(title, for: .normal)
                    isInitialized = true
                }
            }
        }
    }
        
    func setBackgroundColor(_ color: UIColor?, for state: ButtonState) {
        switch state {
        case .disabled:
            disabledBackgroundColor = color
            setTitleColor(UIColor.white, for: .disabled)
        case .normal:
            defaultBackgroundColor = color
            setTitleColor(UIColor.white, for: .normal)
        default:
            break
        }
    }
    
    func setTitleByState(_ title: String, for state: ButtonState) {
        switch state {
        case .disabled:
            disabledTitle = title
        case .normal:
            defaultTitle = title
        }
    }
    
    func pressed(_ isPressed: Bool){
        if (isPressed) {
            setTitle(disabledTitle, for: .normal)
            isEnabled = false
        } else {
            setTitle(defaultTitle, for: .normal)
            isEnabled = true
        }
    }
    
}

