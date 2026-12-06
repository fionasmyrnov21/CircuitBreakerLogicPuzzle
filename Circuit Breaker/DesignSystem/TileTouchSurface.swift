import SwiftUI
import UIKit

struct TileTouchSurface:UIViewRepresentable {
    let identifier:String
    let label:String
    let value:String
    let doubleTap:Bool
    let canSlide:Bool
    let press:()->Void
    let inspect:()->Void
    let drag:(CGPoint)->Void
    let moveDestinations:[String]
    let accessibleSlide:(Int)->Void

    func makeUIView(context:Context)->TileControl { TileControl(frame:.zero) }
    func updateUIView(_ view:TileControl,context:Context) {
        view.accessibilityIdentifier=identifier
        view.accessibilityLabel=label
        view.accessibilityValue=value
        view.configurationData=self
        view.doubleRecognizer.isEnabled=doubleTap
        view.panRecognizer.isEnabled=canSlide
        var actions=[UIAccessibilityCustomAction(name:"Inspect") { _ in inspect();return true }]
        if canSlide {
            for (index,address) in moveDestinations.enumerated() {
                actions.append(UIAccessibilityCustomAction(name:"Move to "+address){_ in accessibleSlide(index);return true})
            }
        }
        view.accessibilityCustomActions=actions
    }
}
final class TileControl:UIControl,UIGestureRecognizerDelegate {
    var configurationData:TileTouchSurface?
    lazy var doubleRecognizer=UITapGestureRecognizer(target:self,action:#selector(doublePressed))
    lazy var panRecognizer=UIPanGestureRecognizer(target:self,action:#selector(dragged(_:)))
    override init(frame:CGRect) {
        super.init(frame:frame)
        backgroundColor = .clear
        isAccessibilityElement=true
        accessibilityTraits = .button
        addTarget(self,action:#selector(singlePressed),for:.touchUpInside)
        addGestureRecognizer(doubleRecognizer)
        let hold=UILongPressGestureRecognizer(target:self,action:#selector(held(_:)))
        hold.minimumPressDuration=0.46
        addGestureRecognizer(hold)
        panRecognizer.delegate=self
        addGestureRecognizer(panRecognizer)
    }
    required init?(coder:NSCoder){ nil }
    override func accessibilityActivate()->Bool {configurationData?.press();return true}
    @objc private func singlePressed(){if configurationData?.doubleTap == false {configurationData?.press()}}
    @objc private func doublePressed(){configurationData?.press()}
    @objc private func held(_ recognizer:UILongPressGestureRecognizer){if recognizer.state == .began {configurationData?.inspect()}}
    @objc private func dragged(_ recognizer:UIPanGestureRecognizer){
        if recognizer.state == .ended {configurationData?.drag(recognizer.translation(in:self))}
    }
    func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldBeRequiredToFailBy otherGestureRecognizer:UIGestureRecognizer)->Bool {
        gestureRecognizer === panRecognizer && otherGestureRecognizer.view is UIScrollView
    }
}

