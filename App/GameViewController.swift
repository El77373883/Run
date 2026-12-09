import UIKit
import SceneKit

/// Otro jugador conectado (se ve como "fantasma" semitransparente).
final class Ghost {
    let node: RunnerNode
    var x: Float = 0, y: Float = 0, dist: Float = 0
    var tx: Float = 0, ty: Float = 0, tdist: Float = 0
    var speed: Float = 0
    var alive = true
    var sliding = false
    init(node: RunnerNode) { self.node = node }
}

final class GameViewController: UIViewController, UITextFieldDelegate {

    // MARK: Escena
    private let scnView = SCNView(frame: .zero)
    private let scene = SCNScene()
    private let cameraNode = SCNNode()
    private let sunNode = SCNNode()
    private let player = RunnerNode(shirt: UIColor(red: 0.95, green: 0.35, blue: 0.12, alpha: 1),
                                    pants: UIColor(red: 0.15, green: 0.22, blue: 0.42, alpha: 1),
                                    cap: UIColor(red: 0.1, green: 0.5, blue: 0.95, alpha: 1))
    private var world: TrackWorld!

    // MARK: Estado de juego
    private enum Phase { case menu, lobby, countdown, running, dead }
    private var phase: Phase = .menu
    private var lane = 1
    private var px: Float = 0, py: Float = 0, vy: Float = 0
    private var dist: Float = 0, speed: Float = 0
    private var slideTimer: Float = 0
    private var coins = 0
    private var countdown: Float = 0
    private var sendTimer: Float = 0
    private var shake: Float = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var link: CADisplayLink?
    private var shownScore = -1
    private var shownCoins = -1

    private let gravity: Float = -40
    private let jumpVelocity: Float = 13.5

    private var score: Int { Int(dist) + coins * 10 }

    // MARK: Red
    private var online = false
    private let net = NetClient()
    private var myId = -1
    private var ghosts: [Int: Ghost] = [:]
    private var lobbyPlayers: [[String: Any]] = []
    private var roomRacing = false
    private let ghostColors: [UIColor] = [
        UIColor(red: 0.2, green: 0.6, blue: 1, alpha: 1), UIColor(red: 0.2, green: 0.85, blue: 0.4, alpha: 1),
        UIColor(red: 0.7, green: 0.35, blue: 0.95, alpha: 1), UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1),
        UIColor(red: 1, green: 0.4, blue: 0.7, alpha: 1), UIColor(red: 0.2, green: 0.9, blue: 0.9, alpha: 1),
        UIColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 1)
    ]

    // MARK: UI
    private let swipeView = SwipeView()
    private let scoreLabel = UILabel()
    private let coinLabel = UILabel()
    private let boardLabel = PaddedLabel()
    private let centerLabel = UILabel()
    private var menuCard: UIView!
    private var lobbyCard: UIView!
    private var overCard: UIView!
    private let nameField = UITextField()
    private let roomField = UITextField()
    private let serverField = UITextField()
    private let menuStatus = UILabel()
    private let lobbyTitle = UILabel()
    private let lobbyList = UILabel()
    private let overTitle = UILabel()
    private let overBody = UILabel()
    private var startRaceButton: UIButton!
    private var replayButton: UIButton!
    private var exitButton: UIButton!
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    // MARK: - Ciclo de vida
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupScene()
        setupUI()
        net.onMessage = { [weak self] m in self?.handle(m) }
        net.onOpen = { [weak self] in self?.sendJoin() }
        net.onClose = { [weak self] reason in self?.connectionLost(reason) }
        loadFields()
        showMenu()

        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    // MARK: - Escena 3D
    private func setupScene() {
        scnView.frame = view.bounds
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = scene
        scnView.backgroundColor = .black
        scnView.antialiasingMode = .multisampling4X
        scnView.preferredFramesPerSecond = 120
        scnView.rendersContinuously = true
        scnView.isPlaying = true
        view.addSubview(scnView)

        scene.background.contents = Tex.sky
        scene.lightingEnvironment.contents = Tex.sky
        scene.lightingEnvironment.intensity = 1.3
        scene.fogStartDistance = 45
        scene.fogEndDistance = 175
        scene.fogDensityExponent = 1.3
        scene.fogColor = Tex.horizon

        let cam = SCNCamera()
        cam.fieldOfView = 64
        cam.zNear = 0.1
        cam.zFar = 400
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.bloomIntensity = 0.35
        cam.bloomThreshold = 0.85
        cam.bloomBlurRadius = 8
        cam.vignettingIntensity = 0.35
        cam.vignettingPower = 0.6
        cam.saturation = 1.08
        cam.contrast = 0.08
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 4, 7)
        scene.rootNode.addChildNode(cameraNode)
        scnView.pointOfView = cameraNode

        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 1900
        sun.color = UIColor(red: 1, green: 0.9, blue: 0.76, alpha: 1)
        sun.castsShadow = true
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.shadowSampleCount = 8
        sun.shadowRadius = 2.5
        sun.shadowColor = UIColor(white: 0, alpha: 0.55)
        sun.orthographicScale = 26
        sun.zNear = 1
        sun.zFar = 140
        sunNode.light = sun
        scene.rootNode.addChildNode(sunNode)

        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 220
        amb.color = UIColor(red: 0.6, green: 0.7, blue: 0.92, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = amb
        scene.rootNode.addChildNode(ambNode)

        world = TrackWorld(parent: scene.rootNode)
        scene.rootNode.addChildNode(player)
    }

    // MARK: - Interfaz
    private func setupUI() {
        swipeView.frame = view.bounds
        swipeView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        swipeView.backgroundColor = .clear
        swipeView.onSwipe = { [weak self] d in self?.handleSwipe(d) }
        swipeView.onTap = { [weak self] in self?.view.endEditing(true) }
        view.addSubview(swipeView)

        for l in [scoreLabel, coinLabel, centerLabel] {
            l.textColor = .white
            l.layer.shadowColor = UIColor.black.cgColor
            l.layer.shadowOpacity = 0.6
            l.layer.shadowRadius = 4
            l.layer.shadowOffset = .zero
            l.translatesAutoresizingMaskIntoConstraints = false
            l.isUserInteractionEnabled = false
            view.addSubview(l)
        }
        scoreLabel.font = .monospacedDigitSystemFont(ofSize: 34, weight: .black)
        coinLabel.font = .monospacedDigitSystemFont(ofSize: 26, weight: .heavy)
        centerLabel.font = .systemFont(ofSize: 110, weight: .black)
        centerLabel.textAlignment = .center

        boardLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        boardLabel.textColor = .white
        boardLabel.numberOfLines = 0
        boardLabel.backgroundColor = UIColor(white: 0, alpha: 0.35)
        boardLabel.layer.cornerRadius = 12
        boardLabel.clipsToBounds = true
        boardLabel.translatesAutoresizingMaskIntoConstraints = false
        boardLabel.isUserInteractionEnabled = false
        view.addSubview(boardLabel)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scoreLabel.topAnchor.constraint(equalTo: g.topAnchor, constant: 10),
            scoreLabel.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 18),
            coinLabel.centerYAnchor.constraint(equalTo: scoreLabel.centerYAnchor),
            coinLabel.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -18),
            boardLabel.topAnchor.constraint(equalTo: scoreLabel.bottomAnchor, constant: 8),
            boardLabel.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 14),
            boardLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 220),
            centerLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            centerLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -60)
        ])

        // Menú principal
        let (menu, ms) = makeCard()
        menuCard = menu
        ms.addArrangedSubview(makeLabel("METRO RUSH", size: 40, weight: .black))
        ms.addArrangedSubview(makeLabel("Corre, esquiva trenes y compite online", size: 15, weight: .semibold, alpha: 0.75))
        styleField(nameField, "Tu nombre")
        ms.addArrangedSubview(nameField)
        ms.addArrangedSubview(makeButton("▶︎  JUGAR SOLO", color: UIColor(red: 0.95, green: 0.4, blue: 0.1, alpha: 1), action: #selector(playSolo)))
        ms.setCustomSpacing(22, after: ms.arrangedSubviews.last!)
        ms.addArrangedSubview(makeLabel("MULTIJUGADOR ONLINE", size: 13, weight: .heavy, alpha: 0.6))
        styleField(roomField, "Código de sala (ej. AMIGOS)")
        roomField.autocapitalizationType = .allCharacters
        ms.addArrangedSubview(roomField)
        styleField(serverField, "Servidor (ej. metro-rush.onrender.com)")
        serverField.keyboardType = .URL
        ms.addArrangedSubview(serverField)
        ms.addArrangedSubview(makeButton("🌐  ENTRAR A SALA", color: UIColor(red: 0.1, green: 0.5, blue: 0.95, alpha: 1), action: #selector(joinOnline)))
        menuStatus.font = .systemFont(ofSize: 13, weight: .semibold)
        menuStatus.textColor = UIColor(red: 1, green: 0.75, blue: 0.5, alpha: 1)
        menuStatus.numberOfLines = 0
        menuStatus.textAlignment = .center
        ms.addArrangedSubview(menuStatus)
        ms.addArrangedSubview(makeLabel("Desliza ← → cambiar de vía · ↑ saltar · ↓ rodar", size: 13, weight: .medium, alpha: 0.7))

        // Sala
        let (lobby, ls) = makeCard()
        lobbyCard = lobby
        lobbyTitle.font = .systemFont(ofSize: 30, weight: .black)
        lobbyTitle.textColor = .white
        lobbyTitle.textAlignment = .center
        ls.addArrangedSubview(lobbyTitle)
        lobbyList.font = .systemFont(ofSize: 17, weight: .semibold)
        lobbyList.textColor = .white
        lobbyList.numberOfLines = 0
        ls.addArrangedSubview(lobbyList)
        startRaceButton = makeButton("🏁  INICIAR CARRERA", color: UIColor(red: 0.15, green: 0.7, blue: 0.3, alpha: 1), action: #selector(startRace))
        ls.addArrangedSubview(startRaceButton)
        ls.addArrangedSubview(makeButton("Salir", color: UIColor(white: 1, alpha: 0.15), action: #selector(leaveRoom)))

        // Fin de partida
        let (over, os) = makeCard()
        overCard = over
        overTitle.font = .systemFont(ofSize: 34, weight: .black)
        overTitle.textColor = .white
        overTitle.textAlignment = .center
        os.addArrangedSubview(overTitle)
        overBody.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        overBody.textColor = .white
        overBody.numberOfLines = 0
        overBody.textAlignment = .center
        os.addArrangedSubview(overBody)
        replayButton = makeButton("↻  OTRA VEZ", color: UIColor(red: 0.95, green: 0.4, blue: 0.1, alpha: 1), action: #selector(replay))
        os.addArrangedSubview(replayButton)
        exitButton = makeButton("MENÚ", color: UIColor(white: 1, alpha: 0.15), action: #selector(backToMenu))
        os.addArrangedSubview(exitButton)
    }

    private func makeCard() -> (UIView, UIStackView) {
        let card = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
        card.layer.cornerRadius = 26
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(stack)
        view.addSubview(card)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -22),
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -20),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -40),
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 40)
        ])
        return (card, stack)
    }

    private func makeLabel(_ text: String, size: CGFloat, weight: UIFont.Weight, alpha: CGFloat = 1) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = UIColor(white: 1, alpha: alpha)
        l.textAlignment = .center
        l.numberOfLines = 0
        return l
    }

    private func makeButton(_ title: String, color: UIColor, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.setTitleColor(UIColor(white: 1, alpha: 0.4), for: .disabled)
        b.titleLabel?.font = .systemFont(ofSize: 19, weight: .heavy)
        b.backgroundColor = color
        b.layer.cornerRadius = 14
        b.heightAnchor.constraint(equalToConstant: 54).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func styleField(_ f: UITextField, _ placeholder: String) {
        f.attributedPlaceholder = NSAttributedString(string: placeholder,
                                                     attributes: [.foregroundColor: UIColor(white: 1, alpha: 0.45)])
        f.textColor = .white
        f.tintColor = .white
        f.font = .systemFont(ofSize: 17, weight: .semibold)
        f.backgroundColor = UIColor(white: 1, alpha: 0.12)
        f.layer.cornerRadius = 12
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        f.leftViewMode = .always
        f.autocorrectionType = .no
        f.autocapitalizationType = .none
        f.returnKeyType = .done
        f.delegate = self
        f.heightAnchor.constraint(equalToConstant: 46).isActive = true
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func setHUD(visible: Bool) {
        scoreLabel.isHidden = !visible
        coinLabel.isHidden = !visible
        boardLabel.isHidden = !(visible && online)
    }

    private func showOnly(_ card: UIView?) {
        for c in [menuCard, lobbyCard, overCard] { c?.isHidden = (c !== card) }
    }

    // MARK: - Datos guardados
    private var playerName: String {
        let t = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Jugador" : String(t.prefix(14))
    }
    private var roomCode: String {
        let t = (roomField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return t.isEmpty ? "PUBLICA" : String(t.prefix(12))
    }
    private func loadFields() {
        let d = UserDefaults.standard
        nameField.text = d.string(forKey: "name") ?? "Jugador\(Int.random(in: 10...99))"
        roomField.text = d.string(forKey: "room") ?? ""
        serverField.text = d.string(forKey: "server") ?? ""
    }
    private func saveFields() {
        let d = UserDefaults.standard
        d.set(nameField.text, forKey: "name")
        d.set(roomField.text, forKey: "room")
        d.set(serverField.text, forKey: "server")
    }

    // MARK: - Bucle principal
    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp
        var dt = Float(lastTimestamp == 0 ? 1.0 / 60.0 : now - lastTimestamp)
        lastTimestamp = now
        dt = min(max(dt, 0), 1.0 / 20.0)
        step(dt)
    }

    private func step(_ dt: Float) {
        let prevDist = dist
        switch phase {
        case .countdown:
            countdown -= dt
            let n = Int(ceil(countdown))
            centerLabel.text = n > 0 ? "\(n)" : "¡YA!"
            if countdown <= 0 {
                phase = .running
                speed = 14
                UIView.animate(withDuration: 0.5, delay: 0.4, options: [],
                               animations: { self.centerLabel.alpha = 0 }, completion: nil)
            }
        case .running:
            speed = min(36, 14 + dist * 0.011)
            dist += speed * dt
            let tx = TrackWorld.laneX[lane]
            px += (tx - px) * min(1, dt * 15)
            if py > 0 || vy > 0 {
                vy += gravity * dt
                py += vy * dt
                if py <= 0 { py = 0; vy = 0 }
            }
            if slideTimer > 0 { slideTimer -= dt }
            world.update(playerDist: dist)
            let got = world.collectCoins(x: px, y: py, from: prevDist, to: dist)
            if got > 0 {
                coins += got
                lightHaptic.impactOccurred(intensity: 0.5)
            }
            if world.hitTest(x: px, y: py, from: prevDist, to: dist, sliding: slideTimer > 0) {
                die()
            }
        case .menu, .lobby, .dead:
            break
        }

        player.position = SCNVector3(px, py, -dist)
        let runAnim: Float
        switch phase {
        case .running: runAnim = speed
        case .dead: runAnim = 0
        default: runAnim = 3
        }
        player.animate(dt: dt, runSpeed: runAnim, airborne: py > 0.05,
                       sliding: slideTimer > 0 && phase == .running)
        updateCamera(dt)
        updateGhosts(dt)

        if online && phase == .running {
            sendTimer -= dt
            if sendTimer <= 0 {
                sendTimer = 0.1
                sendState()
            }
        }
        updateHUD()
    }

    private func updateCamera(_ dt: Float) {
        let target = SIMD3<Float>(px * 0.55, 3.9 + py * 0.45, -dist + 7.2)
        let k = min(1, dt * 8)
        var p = cameraNode.simdPosition
        p += (target - p) * k
        if shake > 0 {
            shake -= dt
            p += SIMD3<Float>(Float.random(in: -1...1), Float.random(in: -1...1), 0) * max(shake, 0) * 0.5
        }
        cameraNode.simdPosition = p
        cameraNode.simdLook(at: SIMD3<Float>(px * 0.35, 1.3 + py * 0.3, -dist - 8))

        let focus = SIMD3<Float>(px, 0, -dist - 10)
        sunNode.simdPosition = focus + SIMD3<Float>(14, 30, 10)
        sunNode.simdLook(at: focus)
    }

    private func snapCamera() {
        cameraNode.simdPosition = SIMD3<Float>(px * 0.55, 3.9, -dist + 7.2)
    }

    private func updateHUD() {
        let s = score
        if s != shownScore {
            shownScore = s
            scoreLabel.text = "\(s)"
        }
        if coins != shownCoins {
            shownCoins = coins
            coinLabel.text = "🪙 \(coins)"
        }
    }

    // MARK: - Controles
    private func handleSwipe(_ d: SwipeView.Direction) {
        guard phase == .running else { return }
        switch d {
        case .left:
            if lane > 0 { lane -= 1 }
        case .right:
            if lane < 2 { lane += 1 }
        case .up:
            if py <= 0.01 {
                vy = jumpVelocity
                py = 0.001
                slideTimer = 0
            }
        case .down:
            slideTimer = 0.75
            if py > 0.01 { vy = -32 }
        }
    }

    // MARK: - Partida
    private func resetRunner() {
        lane = 1
        px = 0; py = 0; vy = 0
        dist = 0; speed = 0
        slideTimer = 0
        coins = 0
        shake = 0
        player.reset()
    }

    private func showMenu() {
        phase = .menu
        showOnly(menuCard)
        setHUD(visible: false)
        centerLabel.alpha = 0
        resetRunner()
        world.reset(seed: 7)
        world.update(playerDist: 0)
        snapCamera()
    }

    private func startRun(seed: UInt64) {
        view.endEditing(true)
        resetRunner()
        world.reset(seed: seed)
        world.update(playerDist: 0)
        snapCamera()
        showOnly(nil)
        setHUD(visible: true)
        phase = .countdown
        countdown = 3
        centerLabel.text = "3"
        centerLabel.alpha = 1
        heavyHaptic.prepare()
    }

    private func die() {
        phase = .dead
        player.crash()
        heavyHaptic.impactOccurred()
        shake = 0.35
        let best = max(UserDefaults.standard.integer(forKey: "best"), score)
        UserDefaults.standard.set(best, forKey: "best")
        if online { sendState() }
        configureOverCard()
        overTitle.text = "¡CHOCASTE!"
        overBody.text = summary() + (online ? "\n\n⏳ Esperando a que terminen los demás…" : "")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self = self, self.phase == .dead else { return }
            self.showOnly(self.overCard)
        }
    }

    private func summary() -> String {
        let best = UserDefaults.standard.integer(forKey: "best")
        return "Distancia: \(Int(dist)) m\nMonedas: \(coins)\nPuntaje: \(score)\nRécord: \(best)"
    }

    private func configureOverCard() {
        if online {
            replayButton.setTitle("🏁  REVANCHA", for: .normal)
            exitButton.setTitle("Salir de la sala", for: .normal)
            replayButton.isEnabled = !roomRacing
        } else {
            replayButton.setTitle("↻  OTRA VEZ", for: .normal)
            exitButton.setTitle("MENÚ", for: .normal)
            replayButton.isEnabled = true
        }
        replayButton.alpha = replayButton.isEnabled ? 1 : 0.5
    }

    // MARK: - Acciones de botones
    @objc private func playSolo() {
        saveFields()
        if online { net.close(); online = false }
        clearGhosts()
        startRun(seed: UInt64.random(in: 1...UInt64.max))
    }

    @objc private func joinOnline() {
        view.endEditing(true)
        saveFields()
        guard let url = NetClient.normalize(serverField.text ?? "") else {
            menuStatus.text = "Escribe la dirección de tu servidor (mira el README)."
            return
        }
        menuStatus.text = ""
        online = true
        myId = -1
        lobbyPlayers = []
        roomRacing = false
        clearGhosts()
        phase = .lobby
        showOnly(lobbyCard)
        lobbyTitle.text = "Sala \(roomCode)"
        lobbyList.text = "Conectando a \(url.host ?? "servidor")…\n\n(Si el servidor gratuito estaba dormido puede tardar hasta 1 minuto)"
        startRaceButton.isEnabled = false
        startRaceButton.alpha = 0.5
        net.connect(url)
    }

    @objc private func startRace() {
        net.send(["t": "start"])
    }

    @objc private func leaveRoom() {
        net.close()
        online = false
        clearGhosts()
        showMenu()
    }

    @objc private func replay() {
        if online {
            if roomRacing {
                overBody.text = (overBody.text ?? "") + "\n\nTodavía hay alguien corriendo."
            } else {
                net.send(["t": "start"])
            }
        } else {
            playSolo()
        }
    }

    @objc private func backToMenu() {
        if online {
            net.close()
            online = false
        }
        clearGhosts()
        showMenu()
    }

    // MARK: - Red
    private func sendJoin() {
        net.send(["t": "join", "room": roomCode, "name": playerName])
    }

    private func sendState() {
        let msg: [String: Any] = [
            "t": "state",
            "lane": lane,
            "x": px,
            "y": py,
            "dist": dist,
            "speed": phase == .running ? speed : 0,
            "alive": phase != .dead,
            "score": score,
            "slide": slideTimer > 0
        ]
        net.send(msg)
    }

    private func connectionLost(_ reason: String) {
        guard online else { return }
        online = false
        clearGhosts()
        boardLabel.isHidden = true
        menuStatus.text = "⚠️ Sin conexión con el servidor (\(reason)). Revisa la dirección; si usas Render gratis, espera ~1 min y vuelve a intentar."
        switch phase {
        case .lobby: showMenu()
        case .dead: configureOverCard()
        default: break
        }
    }

    private func num(_ v: Any?) -> Float { (v as? NSNumber)?.floatValue ?? 0 }

    private func handle(_ m: [String: Any]) {
        guard let t = m["t"] as? String else { return }
        switch t {
        case "welcome":
            myId = (m["id"] as? NSNumber)?.intValue ?? -1
        case "lobby":
            lobbyPlayers = m["players"] as? [[String: Any]] ?? []
            roomRacing = m["racing"] as? Bool ?? false
            refreshLobby()
        case "start":
            guard online, phase == .lobby || phase == .dead else { return }
            let seed = (m["seed"] as? NSNumber)?.uint64Value ?? 1
            clearGhosts()
            startRun(seed: seed)
        case "players":
            applyPlayers(m["list"] as? [[String: Any]] ?? [])
        case "finished":
            roomRacing = false
            showFinal(m["ranking"] as? [[String: Any]] ?? [])
        case "error":
            let msg = m["msg"] as? String ?? "Error del servidor"
            net.close()
            online = false
            menuStatus.text = "⚠️ " + msg
            showMenu()
        default:
            break
        }
    }

    private func refreshLobby() {
        var lines = lobbyPlayers.map { p -> String in
            let name = p["name"] as? String ?? "?"
            let id = (p["id"] as? NSNumber)?.intValue ?? -1
            return "• " + name + (id == myId ? "  (tú)" : "")
        }
        if lines.isEmpty { lines = ["Conectando…"] }
        var text = "Jugadores (\(lobbyPlayers.count)/8):\n" + lines.joined(separator: "\n")
        if roomRacing {
            text += "\n\n⏳ Hay una carrera en curso. Espera a que termine."
        } else if lobbyPlayers.count < 2 {
            text += "\n\nComparte el código «\(roomCode)» y el servidor con tus amigos. Puedes iniciar aunque estés solo."
        }
        lobbyList.text = text
        let can = !roomRacing && net.isOpen
        startRaceButton.isEnabled = can
        startRaceButton.alpha = can ? 1 : 0.5
        if phase == .dead { configureOverCard() }
    }

    private func applyPlayers(_ list: [[String: Any]]) {
        var seen = Set<Int>()
        var rows: [(name: String, score: Int, alive: Bool, me: Bool)] = []
        for p in list {
            let id = (p["id"] as? NSNumber)?.intValue ?? -1
            let name = p["name"] as? String ?? "?"
            let alive = p["alive"] as? Bool ?? false
            if id == myId {
                rows.append((name, score, phase != .dead, true))
                continue
            }
            rows.append((name, (p["score"] as? NSNumber)?.intValue ?? 0, alive, false))
            seen.insert(id)
            let g = ghosts[id] ?? makeGhost(id: id, name: name)
            g.tx = num(p["x"])
            g.ty = num(p["y"])
            g.tdist = num(p["dist"])
            g.speed = num(p["speed"])
            g.sliding = p["slide"] as? Bool ?? false
            if g.alive && !alive { g.node.crash() }
            g.alive = alive
        }
        for (id, g) in Array(ghosts) where !seen.contains(id) {
            g.node.removeFromParentNode()
            ghosts[id] = nil
        }
        rows.sort { $0.score > $1.score }
        let text = rows.enumerated().map { i, r in
            "\(i + 1). \(r.me ? "★ " : "")\(r.name)  \(r.score)\(r.alive ? "" : " 💥")"
        }.joined(separator: "\n")
        boardLabel.text = text
        boardLabel.isHidden = !(online && (phase == .running || phase == .countdown || phase == .dead))
    }

    private func makeGhost(id: Int, name: String) -> Ghost {
        let color = ghostColors[abs(id) % ghostColors.count]
        let node = RunnerNode(shirt: color, pants: UIColor(white: 0.2, alpha: 1), cap: color)
        node.opacity = 0.6

        let text = SCNText(string: name, extrusionDepth: 0)
        text.font = UIFont.systemFont(ofSize: 10, weight: .heavy)
        text.flatness = 0.3
        let mat = SCNMaterial()
        mat.lightingModel = .constant
        mat.diffuse.contents = UIColor.white
        mat.isDoubleSided = true
        text.materials = [mat]
        let tn = SCNNode(geometry: text)
        let (mn, mx) = tn.boundingBox
        tn.pivot = SCNMatrix4MakeTranslation((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, 0)
        tn.scale = SCNVector3(0.035, 0.035, 0.035)
        let holder = SCNNode()
        holder.position = SCNVector3(0, 2.4, 0)
        holder.constraints = [SCNBillboardConstraint()]
        holder.addChildNode(tn)
        node.addChildNode(holder)

        scene.rootNode.addChildNode(node)
        let g = Ghost(node: node)
        ghosts[id] = g
        return g
    }

    private func updateGhosts(_ dt: Float) {
        let k = min(1, dt * 10)
        for g in ghosts.values {
            if g.alive && phase == .running { g.tdist += g.speed * dt }
            g.x += (g.tx - g.x) * k
            g.y += (g.ty - g.y) * k
            g.dist += (g.tdist - g.dist) * k
            g.node.position = SCNVector3(g.x, g.y, -g.dist)
            g.node.animate(dt: dt, runSpeed: g.alive ? g.speed : 0, airborne: g.y > 0.05, sliding: g.sliding)
            g.node.opacity = g.alive ? 0.6 : 0.3
        }
    }

    private func clearGhosts() {
        for g in ghosts.values { g.node.removeFromParentNode() }
        ghosts.removeAll()
        boardLabel.text = ""
    }

    private func showFinal(_ ranking: [[String: Any]]) {
        let medals = ["🥇", "🥈", "🥉"]
        var lines: [String] = []
        for (i, p) in ranking.enumerated() {
            let name = p["name"] as? String ?? "?"
            let sc = (p["score"] as? NSNumber)?.intValue ?? 0
            let id = (p["id"] as? NSNumber)?.intValue ?? -1
            let medal = i < medals.count ? medals[i] : "\(i + 1)."
            lines.append("\(medal) \(name)\(id == myId ? " (tú)" : "")  —  \(sc)")
        }
        if phase == .dead {
            if let first = ranking.first, (first["id"] as? NSNumber)?.intValue == myId {
                overTitle.text = "¡GANASTE! 🏆"
            } else {
                overTitle.text = "FIN DE LA CARRERA"
            }
            overBody.text = summary() + "\n\n🏁 RESULTADO\n" + lines.joined(separator: "\n")
            configureOverCard()
        }
        refreshLobby()
    }
}
