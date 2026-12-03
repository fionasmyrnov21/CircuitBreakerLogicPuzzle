import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    @EnvironmentObject var prefs:Preferences
    @State private var confirm=false
    @State private var about=false
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Terminal configuration",back:{nav.page = .tabs})
            ScrollView {
                VStack(alignment:.leading,spacing:15) {
                    TitleBlock(eyebrow:"Local preferences",title:"Settings")
                    SectionLine(label:"Feedback")
                    Toggle("Sound effects",isOn:prefs.$sound)
                    HStack {Text("Volume");Slider(value:prefs.$volume,in:0...1,onEditingChanged:{editing in if !editing {Feedback.shared.play(prefs)}});Mono("\(Int(prefs.volume*100))%",Ink.sub)}.disabled(!prefs.sound)
                    Toggle("Haptic feedback",isOn:prefs.$haptics)
                    SectionLine(label:"Display & control")
                    Toggle("Reduce visual effects",isOn:prefs.$reduced)
                    Toggle("High contrast",isOn:prefs.$contrast)
                    Toggle("Double-tap to operate",isOn:prefs.$doubleTap)
                    HStack { Text("Interface language");Spacer();Mono("ENGLISH",Ink.cyan) }
                    SectionLine(label:"Trace finish")
                    ForEach(0..<3,id:\.self) { i in
                        let open=ProgressionSystem.cleared(store.data)>=i*10
                        Button {prefs.theme=i} label:{
                            HStack{Circle().fill([Ink.cyan,Ink.green,Ink.amber][i]).frame(width:12,height:12);Text(["Ion cyan","Verdant flux","Solar amber"][i]);Spacer();if !open{Mono("DECK "+digits(i),Ink.sub,9)};Image(systemName:open ? (prefs.theme==i ? "checkmark.circle.fill" : "circle") : "lock").foregroundColor(Ink.sub)}.frame(minHeight:33)
                        }.disabled(!open)
                    }
                    SectionLine(label:"Station data")
                    ActionKey(title:"About Circuit Breaker",symbol:"info.circle",primary:false){about=true}
                    Button("Reset game progress",role:.destructive){confirm=true}.frame(minHeight:44)
                }.padding(18).foregroundColor(Ink.paper)
            }
        }.alert("Reset game progress?",isPresented:$confirm){Button("Cancel",role:.cancel){};Button("Reset progress",role:.destructive){store.reset();prefs.theme=0;nav.game=nil;nav.open(.command)}} message:{Text("This clears circuits, records, designs and unlocks. Your engineer ID is preserved.")}
        .sheet(isPresented:$about){
            SheetFrame(title:"About Circuit Breaker"){
                BrandMark().frame(width:66,height:60)
                Mono("ASTERION  /  ENGINEERING DIVISION",Ink.amber)
                Text("An offline engineering puzzle set aboard the Asterion research station. Rotate traces, shape electrical signals and restore ten damaged decks.")
                Text("Campaign missions and generated circuits are verified against the same deterministic signal model. Your progress and engineer ID are stored on this device.")
                Mono("CIRCUIT BREAKER  /  VERSION 1.0")
            }
        }
    }
}

