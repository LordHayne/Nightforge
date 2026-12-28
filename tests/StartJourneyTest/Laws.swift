import Foundation

/// What must hold once a game has its way, whatever happens between two Plays – and where no way of it is Nightforge's to find.
enum Laws {
    static func check(_ condition: Bool, _ property: String, _ journey: Journey? = nil) { StartJourneyTest.check(condition, property, journey) }

    static func run(_ cases: [StartJourneyTest.Case]) {
        print("")
        kept(cases + StartJourneyTest.onlyTheDiagnosisKnows(cases))
        broken(cases)
        stoodStill(cases)
        notStarting(cases)
        noWay(cases)
        withoutAVX(cases)
        unwatched(cases)
        ruledOut(cases)
        locked()
    }

    // MARK: - What the cause of a failed start rules out

    /// A game that needs DirectX 12 and says so: the player sees that box at most once, however often they only look in –
    /// and a cause read wrongly doesn't hide the way that runs for good.
    static func ruledOut(_ cases: [StartJourneyTest.Case]) {
        var boxes: [Int] = [], reached: [Int] = []
        for one in cases {
            for end in [Player.End.menu, .nightforge] {
                let journey = one.make()
                guard journey.ladder().contains(where: { $0.graphics == .d3dmetal }) else { continue }
                for way in journey.ladder() { journey.ways[way.id] = way.graphics == .d3dmetal ? .works : .namesDirectX12 }
                journey.otherwise = .namesDirectX12
                var seen = 0
                for play in 1...LaunchHealth.doubt {
                    let played = journey.play(Player(stays: 20, end: end))
                    StartJourneyTest.bounded(played, journey)
                    seen += played.starts.filter { $0.kind == .namesDirectX12 }.count
                    check(played.good, "Ein Spiel, das DirectX 12 verlangt, kommt in einem Play nicht auf D3DMetal (Play \(play))", journey)
                }
                check(seen <= 1, "Ein ausgeschlossener Weg bekommt noch einen Start", journey)
                boxes.append(seen)
                // Now for long: proven, and that stays.
                check(journey.play().confirmed && journey.now.way.hasPrefix("d3dmetal"), "Nach kurzen Blicken wird der Weg nicht bewiesen", journey)
            }
            // The box was wrong about it: D3DMetal goes 14 s after its picture, another way runs.
            for good in [GraphicsLayer.dxmt, .dxvk, .wined3d] {
                let journey = one.make(), ladder = journey.ladder()
                guard ladder.contains(where: { $0.graphics == .d3dmetal }), let runs = ladder.last(where: { $0.graphics == good }) else { continue }
                for way in ladder { journey.ways[way.id] = way.graphics == .d3dmetal ? .goneAfterPicture : way.id == runs.id ? .works : .namesDirectX12 }
                let play = (1...16).first { _ in journey.play().good }
                check(play != nil, "Ein zu Unrecht ausgeschlossener Weg wird nie erreicht", journey)
                if let play { reached.append(play) }
            }
        }
        check(!boxes.isEmpty && !reached.isEmpty, "Kein Spiel zu ausgeschlossenen Wegen")
        print("Ausgeschlossen: \(boxes.count) Spiele, das Fenster höchstens \(boxes.max() ?? 0)×; zu Unrecht: erreicht nach höchstens \(reached.max() ?? 0) Plays (\(reached.count) Spiele)")
    }

    /// A journey whose way that works is proven.
    /// `before`: on an engine without D3DMetal.
    static func proven(_ one: StartJourneyTest.Case, bad: Way, before: Bool = false) -> Journey? {
        let journey = one.make()
        if before { journey.d3dMetal = false }
        StartJourneyTest.world(journey, one, bad: one.bad ?? bad)
        for _ in 1...10 {
            let played = journey.play()
            if played.good, played.confirmed { return journey }
        }
        return nil
    }

    // MARK: - A proven way that still works stays

    /// What can happen to a game on its proven way. `short`: a start that ended soon, not through Nightforge.
    enum Event: String, CaseIterable {
        case plays = "lange gespielt"
        case looksIn = "früh beendet über Nightforge"
        case leaves = "früh beendet über das Menü"
        case hiccup = "ein Start endet still"
        case hangs = "ein Start hängt"
        case black = "ein Start bleibt schwarz, beendet über Nightforge"
        case report = "Bericht kommt dazu oder geht"
        case sort = "die Sorte lernt"
        case recipe = "neues Rezept"
        case profile = "ein Profil ohne Mac-Test nennt einen Weg"
        case engine = "neuer Engine-Bau"
        case layer = "Engine-Teil kommt dazu"
        case closed = "Nightforge beendet, Spiel läuft weiter"
    }

    static func happen(_ event: Event, _ journey: Journey, _ random: inout Seeded) {
        journey.trace.append("– \(event.rawValue)")
        switch event {
        case .plays: break
        case .looksIn: journey.play(Player(stays: Double.random(in: 5...55, using: &random), end: .nightforge))
        case .leaves: journey.play(Player(stays: Double.random(in: 5...55, using: &random), end: .menu))
        case .hiccup:
            journey.once = [.endsSilently]
            journey.play()
        case .hangs:
            journey.once = [.hangs]
            journey.play(Player(nerve: Double.random(in: 62...400, using: &random)))
        case .black:
            journey.once = [.black]
            journey.play(Player(patience: Double.random(in: 40...240, using: &random), fidgets: true))
        case .report:
            let source = SourceHint(graphics: [.dxmt, .dxvk, .d3dmetal, .wined3d].randomElement(using: &random)!, source: ["highball", "pcgw", "agw"].randomElement(using: &random)!)
            if journey.reports.isEmpty || random.chance(0.6) { journey.reports.insert(source, at: random.chance(0.5) ? 0 : journey.reports.count) }
            else { journey.reports.remove(at: Int.random(in: journey.reports.indices, using: &random)) }
        case .sort:
            journey.sort = Dictionary(uniqueKeysWithValues: journey.ladder().map { ($0.id, Int.random(in: 0...6, using: &random)) })
        case .recipe:
            let verbs = ["vcrun2019", "vcrun2022", "dotnet48", "d3dx9"].shuffled(using: &random).prefix(Int.random(in: 0...2, using: &random))
            journey.profile = try? JSONDecoder().decode(GameProfile.self, from: JSONSerialization.data(withJSONObject: ["winetricks": Array(verbs)]))
        case .profile:
            let layer = [GraphicsLayer.dxmt, .dxvk, .d3dmetal, .wined3d].randomElement(using: &random)!
            journey.profile = try? JSONDecoder().decode(GameProfile.self, from: JSONSerialization.data(withJSONObject: ["graphics": layer.rawValue]))
        case .engine: journey.engine = "winecx@\(Int.random(in: 2...9, using: &random))"
        case .layer: (journey.d3dMetal, journey.kosmicKrisp) = (true, true)
        case .closed: journey.play(Player(stays: 1800, end: .menu, nightforgeQuits: Double.random(in: 1...300, using: &random)))
        }
    }

    static func kept(_ cases: [StartJourneyTest.Case]) {
        // One thing at a time: the next Play is on the same way, and it's proven again after a Play that lasts.
        var random = Seeded(state: 7 + StartJourneyTest.seed)
        for event in Event.allCases {
            for one in cases {
                guard let journey = proven(one, bad: .endsSilently, before: event == .layer) ?? proven(one, bad: .endsSilently) else { continue }
                let way = journey.now.way
                happen(event, journey, &random)
                check(journey.now.way == way, "Ein Ereignis nimmt einem bewiesenen Weg den Platz: \(event.rawValue)", journey)
                let played = journey.play()
                check(played.good && played.confirmed && journey.now.way == way, "Nach einem Ereignis läuft der bewiesene Weg nicht weiter: \(event.rawValue)", journey)
            }
        }
        // All of it in a row. Never twice running an end the way has to answer for – two in a row take its proof by design
        // (GTFO, 5.12.2026), and what comes then is the journey's matter; a Play nobody watched between them doesn't part them.
        // Nor a start that fails right after a new recipe: the way was proven for the old one (step E4).
        // One that says little – the player left, a picture that stood still as they quit – costs it nothing even then.
        let speaksAgainst: Set<Event> = [.leaves, .hiccup, .hangs, .black], saysLittle: Set<Event> = [.leaves, .black]
        var lost = 0, plays = 0
        for round in 0..<3 {
            for one in cases {
                let bad = Way.failures[(round * 5 + one.name.count) % Way.failures.count]
                guard let journey = proven(one, bad: bad, before: round == 2) ?? proven(one, bad: bad) else { continue }
                let way = journey.now.way
                var last = Event.plays
                for _ in 0..<40 {
                    var event = Event.allCases.randomElement(using: &random)!
                    if speaksAgainst.contains(event), speaksAgainst.contains(last) || last == .recipe && !saysLittle.contains(event) { event = .plays }
                    if speaksAgainst.contains(event) || event == .plays { last = event }
                    if [.recipe, .profile].contains(event), last == .plays { last = .recipe }
                    if event == .plays { journey.play() }
                    happen(event, journey, &random)
                    plays += 1
                    if journey.now.way != way {
                        lost += 1
                        journey.trace.append("– jetzt \(journey.now.way) von \(journey.ladder().map(\.id)), gespeichert \(LaunchHealth.savedLadder(journey.id) ?? []), Profil \(journey.profile?.graphics?.rawValue ?? "–"), Berichte \(journey.reports.map(\.graphics.rawValue))")
                        check(false, "Ein bewiesener Weg geht im Lauf der Zeit verloren", journey)
                        break
                    }
                }
            }
        }
        print("Treue: \(plays) Ereignisse auf bewiesenen Wegen, \(lost) verloren")
        // A player who leaves through the game's menu within a minute, again and again: how long until the way is back.
        // Up to three times in a row the way stays where it is and proven: their hands were at the controls (HandsWatch), and
        // such an end is most likely their own. God of War Ragnarök lost its proof to two of them on 24.12.2026.
        for times in [1, 2, 3, 6] {
            var back: [Int] = [], never = 0
            for bad in Way.failures {
                for one in cases {
                    guard let journey = proven(one, bad: bad) else { continue }
                    let way = journey.now.way
                    for _ in 0..<times { journey.play(Player(stays: 20, end: .menu)) }
                    if times < LaunchHealth.playersEnds {
                        check(journey.now.way == way && journey.now.confirmed,
                              "\(times)× früh über das Menü beendet nimmt einem bewiesenen Weg den Beweis oder den Platz", journey)
                    }
                    if let play = (1...12).first(where: { _ in journey.play().good }) { back.append(play) } else { never += 1 }
                }
            }
            check(never == 0, "Nach \(times)× frühem Beenden über das Menü kommt ein laufender Weg nie wieder")
            print("  \(times)× in Folge nach 20 s über das Menü beendet: danach läuft das Spiel im Mittel beim \(String(format: "%.2f", Double(back.reduce(0, +)) / Double(max(1, back.count)))). Play, spätestens beim \(back.max() ?? 0).")
        }
    }

    // MARK: - A proven way an update breaks is left

    static func broken(_ cases: [StartJourneyTest.Case]) {
        print("Ein bewiesener Weg geht nach einem Update kaputt (Plays, bis das Spiel auf einem anderen läuft: geduldig Ø/max, immer gleicher Spieler Ø/max)")
        for kind in Way.failures {
            var patient: [Int] = [], same: [Int] = []
            var random = Seeded(state: 11 + StartJourneyTest.seed)
            for round in 0..<3 {
                for one in cases {
                    guard let journey = proven(one, bad: .endsSilently) else { continue }
                    let ladder = journey.ladder().map(\.id), was = journey.now.way
                    guard let other = ladder.filter({ $0 != was }).randomElement(using: &random) else { continue }
                    // The update breaks its way and mends another.
                    journey.ways = [was: kind, other: .works]
                    journey.otherwise = [.endsSilently, kind].randomElement(using: &random)!
                    var player = round == 0 ? Player.patient : .any(&random)
                    player.stays = 1800
                    var reached: Int?
                    for play in 1...StartJourneyTest.limit {
                        let played = journey.play(player)
                        StartJourneyTest.bounded(played, journey)
                        if played.good, played.confirmed {
                            reached = play
                            break
                        }
                    }
                    if reached == nil, player.leavesTooSoon { continue }
                    check(reached != nil, "Ein bewiesener Weg, der kaputt ist, wird nicht verlassen: \(kind.label)", journey)
                    if let reached { if round == 0 { patient.append(reached) } else { same.append(reached) } }
                }
            }
            func text(_ list: [Int]) -> String { list.isEmpty ? "–" : String(format: "%.2f/%d", Double(list.reduce(0, +)) / Double(list.count), list.max()!) }
            print("  " + kind.label.padding(toLength: 32, withPad: " ", startingAt: 0) + text(patient) + "   " + text(same))
        }
    }

    // MARK: - A picture that stands still

    /// Frames drawn before it stood still prove nothing (DXMT logs them): the end of such a start never proves its way, whoever
    /// ends it and whether Nightforge still runs then – and the watch ends with the game, also under the player's next Play of it.
    static func stoodStill(_ cases: [StartJourneyTest.Case]) {
        let picture = 12.0, frozen = 52.0
        // Quit by a player who moves the mouse, gone by itself, and Nightforge quit in between: 18 s after it stood still, the
        // game running on black for half an hour.
        let ends: [(way: Way, player: Player)] = [
            (.freezes, Player(patience: 20, fidgets: true)), (.freezes, Player(patience: 200, fidgets: true)),
            (.freezes, Player(patience: 20, fidgets: true, again: true)), (.freezes, Player(patience: 200, fidgets: true, again: true)),
            (.freezesAndGoes, Player(patience: 900, fidgets: true)), (.freezesAndGoes, Player(patience: 900, fidgets: true, again: true)),
            (.freezes, Player(patience: 1800, fidgets: true, nightforgeQuits: frozen - picture + 18)),
            (.black, Player(patience: 1800, fidgets: true, nightforgeQuits: 60)),
        ]
        for one in cases {
            for end in ends {
                let journey = one.make()
                journey.otherwise = end.way
                for _ in 1...4 {
                    journey.play(end.player)
                    journey.review(journey.ladder())  // what the next Play does first
                    check(!journey.now.confirmed, "Ein Weg, dessen Bild stillstand, gilt durch dieses Ende als bewiesen", journey)
                }
                // On the way it was proven on: no new proof either, and the way that works now is found.
                guard let proven = proven(one, bad: .endsSilently) else { continue }
                let was = proven.now.way
                guard let other = proven.ladder().map(\.id).first(where: { $0 != was }) else { continue }
                proven.ways = [was: end.way, other: .works]
                for _ in 1...3 { proven.play(end.player) }
                proven.review(proven.ladder())
                check(end.player.nightforgeQuits != nil || end.way == .freezesAndGoes || !(proven.now.way == was && proven.now.confirmed),
                      "Ein bewiesener Weg, dessen Bild dreimal stillstand, gilt weiter als bewiesen", proven)
            }
        }
        // A picture that only paused – a loading screen, the player gone for a moment – and moves on costs nothing: in Nightforge's
        // watch (StillPicture.stands goes), and so in the mark it leaves.
        let game = StartJourneyTest.journey(StartJourneyTest.games[0]), began = game.clock
        LaunchHealth.noteStill(game.id, true, since: began, at: began.addingTimeInterval(40))
        check(LaunchHealth.stoodStill(game.id, since: began) && !LaunchHealth.stoodStill(game.id, since: began.addingTimeInterval(60)),
              "Das Zeichen vom Stillstand gilt nicht nur für seinen Start")
        LaunchHealth.noteStill(game.id, false, since: began, at: began.addingTimeInterval(50))
        check(!LaunchHealth.stoodStill(game.id, since: began), "Ein Bild, das weiterläuft, gilt weiter als still")
    }

    // MARK: - "Isn't starting?", answered with Quit Game

    /// The curtain asks after a minute, and a game that builds its shaders may take longer: on a way not proven the first such
    /// answer moves nothing while the game works, the second in a row does – and the first where the game stood idle.
    static func notStarting(_ cases: [StartJourneyTest.Case]) {
        let hasty = Player(nerve: 70)
        for one in cases where one.make().ladder().count > 1 {
            func first(_ way: Way) -> Journey {
                let journey = one.make()
                journey.otherwise = way
                return journey
            }
            let late = first(.worksLate), way = late.now.way
            late.play(hasty)
            check(late.now.way == way, "Das erste „startet nicht“ nimmt einem Weg, auf dem das Spiel noch arbeitet, den Platz", late)
            check(late.play().confirmed && late.now.way == way, "Nach einem „startet nicht“ wird der Weg, der läuft, nicht bewiesen", late)
            let busy = first(.hangsBusy)
            busy.play(hasty)
            busy.play(hasty)
            check(busy.now.way != way, "Das zweite „startet nicht“ in Folge führt nicht weiter", busy)
            // … in a row: a picture between the two starts that over.
            let apart = first(.hangsBusy)
            apart.play(hasty)
            apart.once = [.works]
            apart.play(Player(stays: 10, end: .nightforge))
            apart.play(hasty)
            check(apart.now.way == way, "Zwei „startet nicht“ mit einem Bild dazwischen gelten als zwei in Folge", apart)
            for kind in [Way.hangs, .standsAtBox] {
                let idle = first(kind)
                idle.play(hasty)
                check(idle.now.way != way, "„Startet nicht“ an einem Spiel, das nichts tut, führt nicht gleich weiter: \(kind.label)", idle)
            }
            // After a new recipe the way stands as a proven one's: a black picture, then "isn't starting", each once, and both in a
            // row take its proof, not its place.
            guard let journey = proven(one, bad: .endsSilently) else { continue }
            let was = journey.now.way
            var random = Seeded(state: 5)
            journey.profile = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"winetricks": ["dotnet48"]}"#.utf8))
            happen(.black, journey, &random)
            check(journey.now.way == was, "Nach einem neuen Rezept kostet ein Standbild beim Beenden den Weg seinen Platz", journey)
            journey.once = [.hangsBusy]
            journey.play(hasty)
            check(journey.now.way == was, "Standbild und „startet nicht“ nach einem neuen Rezept kosten den Weg seinen Platz", journey)
            check(journey.play().confirmed && journey.now.way == was, "Nach Standbild, „startet nicht“ und neuem Rezept läuft der Weg nicht weiter", journey)
        }
    }

    // MARK: - No way works

    /// Every way tried, every one broken: what the next Play does, and that no two ways take turns while a third had no start.
    static func noWay(_ cases: [StartJourneyTest.Case]) {
        var random = Seeded(state: 13 + StartJourneyTest.seed)
        print("Kein Weg läuft (Starts je Play ab dem 4. Play, und wie viele Wege in 12 Plays drankamen)")
        for kind in Way.failures.map(Optional.some) + [nil] {
            var starts: [Int] = [], gaveUp = 0, plays = 0
            for one in cases {
                let journey = one.make()
                for way in journey.ladder() { journey.ways[way.id] = kind ?? Way.failures.randomElement(using: &random)! }
                var tried = Set<String>()
                for play in 1...12 {
                    let played = journey.play()
                    StartJourneyTest.bounded(played, journey)
                    tried.formUnion(played.starts.map(\.way))
                    check(!played.confirmed, "Ein kaputter Weg gilt als bewiesen", journey)
                    if play >= 4 {
                        starts.append(played.starts.count)
                        plays += 1
                        if played.gaveUp { gaveUp += 1 }
                    }
                }
                check(tried.isSuperset(of: journey.ladder().map(\.id)), "Ein Weg der Leiter kommt nie dran, während andere sich abwechseln", journey)
            }
            print("  " + (kind?.label ?? "alles gemischt").padding(toLength: 32, withPad: " ", startingAt: 0)
                  + String(format: "Ø %.2f, max %d, „jeden Weg versucht“ in %d %% der Plays", Double(starts.reduce(0, +)) / Double(starts.count), starts.max()!, 100 * gaveUp / plays))
        }
    }

    /// An illegal instruction only a later way of the ladder shows, and a way before it that runs without the AVX hint: found.
    /// Where none runs without it either, the hint comes back.
    static func withoutAVX(_ cases: [StartJourneyTest.Case]) {
        var latest = 0, ladders = 0
        for one in cases {
            let ladder = one.make().ladder()
            for (good, saying) in ladder.indices.flatMap({ good in ladder.indices.dropFirst(good + 1).map { (good, $0) } }) {
                let journey = one.make()
                for (index, way) in ladder.enumerated() {
                    journey.ways[way.id] = index == good ? .needsAVXOff : index == saying ? .illegalInstruction : .endsSilently
                }
                let play = (1...8).first { _ in journey.play().good }
                check(play != nil, "Ein Weg, der ohne AVX läuft, wird nie erreicht", journey)
                latest = max(latest, play ?? 0)
                ladders += 1
            }
            let journey = one.make()
            journey.otherwise = .illegalInstruction
            var back = false
            for _ in 1...4 {
                journey.play()
                back = back || !LearnedFixes.learned(journey.id).noAVX
            }
            check(back, "AVX bleibt aus, obwohl kein Weg ohne AVX läuft", journey)
        }
        check(ladders > 0, "Keine Leiter zu AVX")
        print("Läuft nur ohne AVX, ein späterer Weg sagt es: erreicht nach höchstens \(latest) Plays (\(ladders) Leitern)")
    }

    // MARK: - Nightforge quit during the game

    /// Nobody watches: the next Play reads how it ended (LaunchHealth.review).
    static func unwatched(_ cases: [StartJourneyTest.Case]) {
        var random = Seeded(state: 17 + StartJourneyTest.seed), mistaken: [Way: Int] = [:]
        for kind in Way.failures {
            for one in cases {
                let journey = one.make()
                StartJourneyTest.world(journey, one, bad: kind)
                var player = Player.any(&random)
                player.nightforgeQuits = Double.random(in: 1...120, using: &random)
                for _ in 1...3 {
                    journey.play(player)
                    let way = journey.now
                    if way.confirmed, !journey.kind(way.way).good { mistaken[kind, default: 0] += 1 }
                }
                var score = StartJourneyTest.Score()
                StartJourneyTest.travel(journey, into: &score) { .patient }
                check(score.proven.count == 1, "Nach Starts ohne Beobachtung wird der Weg, der läuft, nicht gefunden", journey)
            }
        }
        // Steam's log says how long a game ran, not what it showed: three minutes of a hang or of a black screen that nobody
        // watched count as played, as up to now. It's made good by the next starts Nightforge sees (checked above).
        let unseen: Set<Way> = [.black, .hangs, .hangsBusy]
        check(Set(mistaken.keys).isSubset(of: unseen), "Ohne Beobachtung gilt ein kaputter Weg als bewiesen: \(mistaken)")
        print("Nightforge während des Spiels beendet, 3 Plays in Folge: kaputter Weg danach als bewiesen geführt "
              + (mistaken.isEmpty ? "0×" : mistaken.sorted { $0.value > $1.value }.map { "\($0.value)× \($0.key.label)" }.joined(separator: ", ")))
    }

    // MARK: - Ways that aren't Nightforge's to change

    static func locked() {
        var random = Seeded(state: 19 + StartJourneyTest.seed)
        for game in StartJourneyTest.games {
            for kind in Way.failures + [.works] {
                // A cheat protection of the game's own, and an anti-cheat its files show.
                for antiCheat in [[], ["EasyAntiCheat"]] {
                    let journey = StartJourneyTest.journey(game)
                    journey.locked = true
                    journey.analysis.antiCheat = antiCheat
                    journey.otherwise = kind
                    let way = journey.now.way
                    for _ in 0..<8 {
                        let played = journey.play(.any(&random))
                        check(played.starts.allSatisfy { $0.way == way } && journey.now.way == way, "Mit Anti-Cheat ändert sich der Weg von selbst: \(kind.label)", journey)
                        check(played.starts.count <= 1 + NextStart.againLimit, "Mit Anti-Cheat startet ein Play zu oft", journey)
                        check(journey.ladder().map(\.id) == journey.ladder().map(\.id) && LadderGrowth.kept(journey.id).isEmpty, "Mit Anti-Cheat wächst die Leiter", journey)
                    }
                }
                // The player's own layer.
                let journey = StartJourneyTest.journey(game)
                journey.fixed = .dxvk
                journey.otherwise = kind
                for _ in 0..<6 {
                    let played = journey.play(.any(&random))
                    check(played.starts.allSatisfy { $0.way == "dxvk" }, "Der vom Spieler gewählte Weg ändert sich von selbst: \(kind.label)", journey)
                }
                check(LaunchHealth.savedLadder(journey.id) == nil, "Auf dem Weg des Spielers wird etwas gelernt", journey)
            }
            // Another company's launcher in front: what it does says nothing of the way, proven or not.
            for plays in 0...1 {
                let journey = StartJourneyTest.journey(game)
                journey.otherwise = .works
                for _ in 0..<plays { journey.play() }
                let before = journey.now
                for minutes in [0.2, 1, 5, 40] { journey.playThroughStarter(for: minutes) }
                journey.review(journey.ladder())
                check(journey.now == before, "Ein Starter davor ändert den Weg", journey)
            }
            // The Mac version has no ways: nothing is waited for, judged or kept for it (LibraryModel.launch has no ladder then).
            let mac = StartJourneyTest.journey(game).id
            LaunchHealth.confirm(mac, [])
            check(LaunchHealth.endedBriefly(mac, [], way: "") == .ignored && LaunchHealth.endedWithoutPicture(mac, [], way: "") == .ignored
                  && !LaunchHealth.waitsForPicture(onLadder: false, proven: false, ownLauncher: false, antiCheat: false)
                  && !LaunchHealth.stillPictureCounts(onLadder: true, locked: false, macVersion: true)
                  && LaunchHealth.leftToTry(mac, [], started: [], locked: false) == nil, "Für die Mac-Fassung wird ein Weg geführt")
        }
    }
}
