import SwiftUI

struct CommandScreen: View {
    @EnvironmentObject var nav: Navigator
    @EnvironmentObject var store: StationStore
    @State private var showsPolicy = false
    var body: some View {
        GeometryReader { geo in
            VStack(spacing:0) {
                Mast(label:"Station engineering",trailing:{nav.page = .settings})
                ScrollView {
                    VStack(spacing:15) {
                        ZStack(alignment:.bottomLeading) {
                            Ink.panel
                            VStack(spacing:0) { OrbitalPlate(name:"Orbital",align:.center); Color.clear.frame(height:93) }
                            LinearGradient(stops:[.init(color:.clear,location:0.41),.init(color:Ink.bg.opacity(0.77),location:0.69),.init(color:Ink.bg,location:0.99)],startPoint:.top,endPoint:.bottom)
                            VStack(alignment:.leading,spacing:4) {
                                HStack(spacing:7) { Rectangle().fill(Ink.amber).frame(width:21,height:2); Mono("ORBITAL REPAIR DIVISION",Ink.amber,9) }
                                VStack(alignment:.leading,spacing:-19) {
                                    Display("CIRCUIT",62,italic:true)
                                    Display("BREAKER",62,italic:true)
                                }
                            }.padding(.leading,17).padding(.bottom,12)
                            VStack {
                                HStack { Tag(text:"FIG. 01  /  ASTERION",color:Ink.paper).background(Ink.bg.opacity(0.72)); Spacer(); Image(systemName:"scope").font(.system(size:15)).foregroundColor(Ink.paper) }
                                Spacer()
                                HStack { Spacer(); VStack(alignment:.trailing,spacing:4) { Mono("TALOS IV",Ink.paper,9); Mono("SURVEY ORBIT",Ink.sub,8) } }
                            }.padding(13)
                        }.frame(height:max(293,min(392,geo.size.height*0.49))).clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
                        VStack(spacing:9) {
                            HStack {
                                Mono("CAMPAIGN  /  "+nav.repo.levels[nav.nextIndex].id,Ink.amber,9)
                                Spacer()
                                Mono("\(ProgressionSystem.cleared(store.data))% RESTORED",Ink.sub,9)
                            }
                            ActionKey(title:store.data.introduced ? "Continue campaign" : "Begin campaign") { nav.campaign() }.accessibilityIdentifier("begin")
                        }
                        HStack(spacing:10) {
                            Image(systemName:"square.stack.3d.up").foregroundColor(Ink.cyan).font(.system(size:18))
                            VStack(alignment:.leading,spacing:4) {
                                Mono("ACTIVE DECK  /  "+digits(nav.nextIndex/10+1),Ink.sub,8)
                                Text(nav.repo.decks[nav.nextIndex/10].name).font(.system(size:14,weight:.semibold)).foregroundColor(Ink.paper)
                            }
                            Spacer()
                            VStack(alignment:.trailing,spacing:5) {
                                Mono("\(ProgressionSystem.count(nav.nextIndex/10,store.data)) / 10 SYSTEMS",Ink.sub,8)
                                Meter(fraction:Double(ProgressionSystem.count(nav.nextIndex/10,store.data))/10,segments:10).frame(width:74)
                            }
                        }.padding(.horizontal,12).padding(.vertical,9).background(Ink.panel)
                        SectionLine(label:"Flight operations")
                        HStack(spacing:10) {
                            OperationCard(icon:"point.3.connected.trianglepath.dotted",title:"Station atlas",detail:"10 DECKS",accent:Ink.cyan) { nav.open(.atlas) }
                            OperationCard(icon:"waveform.path.ecg",title:"Game modes",detail:"04 PROGRAMS",accent:Ink.amber) { nav.page = .modes }
                        }
                    }.padding(.horizontal,18).padding(.top,6).padding(.bottom,15)
                }.scrollIndicators(.hidden)
                Button { showsPolicy = true } label: {
                    Label("Privacy Policy", systemImage: "hand.raised")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Ink.amber)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Ink.panel)
                }
                .fullScreenCover(isPresented: $showsPolicy) {
                    BrowserPage(address: BrowserPage.privacyAddress)
                        .overlay(alignment: .topTrailing) {
                            Button("Done") { showsPolicy = false }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .padding(.horizontal)
                        }
                        .statusBarHidden(true)
                }
            }
        }
    }
}
struct OperationCard: View {
    var icon:String, title:String, detail:String, accent:Color
    var action:()->Void
    var body: some View {
        Button(action:action) {
            VStack(alignment:.leading,spacing:6) {
                HStack { Image(systemName:icon).foregroundColor(accent); Spacer(); Image(systemName:"arrow.up.right").font(.system(size:10,weight:.bold)).foregroundColor(Ink.sub) }
                Display(title,21)
                Mono(detail,Ink.sub,8)
            }.padding(12).background(Cut(cut:7).fill(Ink.panel)).overlay(Cut(cut:7).strokeBorderLike(Ink.line))
        }.accessibilityLabel(title)
    }
}
struct IntroScreen: View {
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Mission briefing",back:{nav.open(.command)})
            ScrollView {
                VStack(alignment:.leading,spacing:17) {
                    ZStack(alignment:.bottomLeading) {
                        OrbitalPlate(name:"Hull")
                        LinearGradient(colors:[.clear,Ink.bg.opacity(0.9)],startPoint:.center,endPoint:.bottom)
                        VStack(alignment:.leading,spacing:4) { Tag(text:"INCIDENT  /  04:17"); Display("DISTRESS SIGNAL",36,italic:true) }.padding(15)
                    }.frame(height:230).clipShape(Cut())
                    SectionLine(label:"Incoming transmission",trailing:"ASTERION OS")
                    Text(nav.repo.decks[0].story).font(.system(size:19,weight:.medium)).foregroundColor(Ink.paper)
                    Text("You are the engineer on the last working terminal. Restore each circuit to bring the ten decks back online.").font(.system(size:15)).foregroundColor(Ink.sub)
                    ActionKey(title:"Enter first circuit"){store.edit{$0.introduced=true}; nav.play(nav.repo.levels[nav.nextIndex],.campaign)}
                    ActionKey(title:"Practice controls",symbol:"scope",primary:false){nav.launch(.training)}
                }.padding(18)
            }
        }
    }
}

