import Foundation

@main
struct BuildCampaign {
    static func main() throws {
        let titles = [
            "First Light|Cold Start|Battery Spine|Quiet Current|Return Path|Split Rail|Standby Feed|Reserve Line|Bus Recovery|Emergency Grid",
            "Intake Valve|Breathing Room|Oxygen Loop|Airlock Seal|Pressure Step|Greenhouse Fan|Scrubber Bank|Lung Capacity|Atmosphere Test|Living Quarters",
            "Carrier Wave|Echo Chamber|Downlink|Beacon Sweep|Relay Mast|Noise Floor|Long Distance|Signal Ladder|Listening Post|First Contact",
            "Gyro Drift|North Vector|Star Tracker|Blind Angle|Fixed Bearing|Arc Minute|Course Lock|Burn Window|Orbital Fix|True Heading",
            "Phase Shift|Ion Sample|Pulse Chamber|Blue Spectrum|Cold Crucible|Glass Lattice|Control Group|Phase Memory|Dual Reading|Field Report",
            "Cold Return|Insulated Run|Heat Exchange|Twin Channel|Pump Array|Radiator Fin|Parallel Flow|Thermal Margin|Ice Line|Equilibrium",
            "Joint Command|Crane Permit|Service Hatch|Dual Control|Torque Limit|Docking Arm|Load Sharing|Workshop Bus|Twin Keys|Heavy Lift",
            "Silent Input|Odd Parity|Dark Logic|Mirror Test|Quiet Branch|One Voice|Memory Trace|False Echo|Parity Lock|Awakening",
            "Flux Limit|Reactor Gain|Phase Boundary|Safe Margin|Control Rod|Thermal Gate|Core Sample|Containment|Primary Feed|Ignition",
            "Command Ring|Truth Table|Final Relay|Deep Crossing|Signal Dawn|Common Cause|Outer Shell|Inner Voice|Return Orbit|Station Heart"
        ]
        var levels = [Level]()
        for tier in 0..<10 {
            for j in 0..<10 {
                let name = String(titles[tier].split(separator:"|")[j])
                let seed = UInt64(994391 + tier*101733 + j*7357)
                guard var level = ProceduralLevelGenerator.make(seed:seed,tier:tier,number:j+1,name:name) else {
                    throw NSError(domain:"Generation",code:tier*10+j)
                }
                level.id = String(format:"CB-%03d",tier*10+j+1)
                if tier == 0 && j == 0 {
                    var board = Array(repeating:Tile(),count:16)
                    board[4] = Tile(part:.source,locked:true)
                    board[5] = Tile(part:.elbow,turn:2)
                    board[9] = Tile(part:.elbow,turn:0)
                    board[10] = Tile(part:.elbow,turn:3)
                    board[6] = Tile(part:.straight,turn:1)
                    board[2] = Tile(part:.elbow,turn:1)
                    board[3] = Tile(part:.receiver,locked:true)
                    board[12] = Tile(part:.damaged,locked:true)
                    level.solution = board
                    level.start = board
                    level.start[9].turn = 3
                    level.start[2].turn = 0
                }
                if tier == 9 && j == 9 {
                    var board = Array(repeating:Tile(),count:100)
                    func put(_ i:Int,_ part:Part,_ turn:Int=0,_ family:Signal = .ion,_ units:Int=1) {
                        board[i]=Tile(part:part,turn:turn,locked:[Part.source,.receiver,.fixed].contains(part),family:family,units:units)
                    }
                    put(50,.source,0,.ion,3); put(51,.resistor); put(52,.fuse); put(53,.converter)
                    put(54,.fixed); put(55,.cross); put(56,.diode); put(57,.relay); put(58,.amplifier); put(59,.receiver,0,.pulse,3)
                    put(45,.straight,1); put(35,.bridge); put(25,.straight,1); put(15,.receiver,3,.pulse,2)
                    put(65,.straight,1); put(75,.elbow); put(76,.straight); put(77,.receiver,0,.pulse,2)
                    put(30,.source); put(31,.fixed); put(32,.and); put(22,.source,1); put(33,.straight); put(34,.diode)
                    put(36,.straight); put(37,.elbow,3); put(27,.straight,1); put(17,.receiver,3)
                    for i in [3,11,19,24,46,61,73,78,83,98] { put(i,.damaged) }
                    level.size=10; level.solution=board; level.slide=[45,44]
                    for i in [51,53,56,58,25,65,75,32,34,37,27] { board[i].activate() }
                    board[57].on=false; board.swapAt(45,44); level.start=board
                }
                guard LevelValidator.valid(level), CircuitSolver.solve(level,from:level.start,seconds:3) != nil else {
                    throw NSError(domain:"Validation",code:tier*10+j)
                }
                levels.append(level)
            }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(levels).write(to:URL(fileURLWithPath:"Circuit Breaker/Resources/Campaign.json"),options:.atomic)
        print("Validated and exported \(levels.count) campaign boards.")
    }
}

