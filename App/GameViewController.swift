import UIKit
import SceneKit

/// Otro jugador conectado (se ve semitransparente con su propia skin).
final class Ghost {
    let node: RunnerNode
    var x: Float = 0, y: Float = 0, dist: Float = 0
    var tx: Float = 0, ty: Float = 0, tdist: Float = 0
    var speed: Float = 0
    var alive = true
    var sliding = false
    init(node: RunnerNode) { self.node = node }
}

final class GameViewController: UIViewController, UITextFieldDelegate,
                                UICollectionViewDataSource, UICollectionViewDelegate {

    // MARK: Escena
    private let scnView = SCNView(frame: .zero)
    private let scene = SCNScene()
    private let cameraNode = SCNNode()
    private let sunNode = SCNNode()
    private let keyLightNode = SCNNode()
    private let podium = SCNNode()
    private let snowNode = SCNNode()
    private let santa = Xmas.makeSleighTeam()
    private var santaT: Float = 2
    private var santaDir: Float = 1
    private let player = RunnerNode(look: Inventory.shared.look)
    private var world: TrackWorld!

    // MARK: Estado
    private enum Phase { case menu, shop, online, room, countdown, running, dead }
    private var phase: Phase = .menu
    private var isShowcase: Bool {
        switch phase {
        case .menu, .shop, .online, .room: return true
        default: return false
        }
    }
    private var lane = 1
    private var px: Float = 0, py: Float = 0, vy: Float = 0
    private var dist: Float = 0, speed: Float = 0
    private var slideTimer: Float = 0
    private var coins = 0
    private var countdown: Float = 0
    private var sendTimer: Float = 0
    private var shake: Float = 0
    private var lobbyYaw: Float = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var link: CADisplayLink?
    private var shownScore = -1
    private var shownCoins = -1

    private let gravity: Float = -40
    private let jumpVelocity: Float = 13.5
    private var score: Int { Int(dist) + coins * 10 }
    private let inv = Inventory.shared

    // MARK: Red
    private var online = false
    private let net = NetClient()
    private var myId = -1
    private var ghosts: [Int: Ghost] = [:]
    private var lobbyPlayers: [[String: Any]] = []
    private var roomRacing = false

    // MARK: Tienda
    private var lockerMode = false
    private var shopCategory: Category = .character
    private var shopItems: [ShopItem] = []
    private var selectedItemId: String?

    // MARK: UI
    private let swipeView = SwipeView()
    private let scoreLabel = UILabel()
    private let coinLabel = UILabel()
    private let boardLabel = PaddedLabel()
    private let centerLabel = UILabel()
    private let coinPill = PaddedLabel()
    private let lobbyHUD = PassthroughView()
    private var profileButton: UIButton!
    private let menuStatus = UILabel()
    private var onlineCard: UIView!
    private var roomCard: UIView!
    private var overCard: UIView!
    private var shopPanel: UIView!
    private let roomField = UITextField()
    private let serverField = UITextField()
    private let roomTitle = UILabel()
    private let roomList = UILabel()
    private let overTitle = UILabel()
    private let overBody = UILabel()
    private var startRaceButton: UIButton!
    private var replayButton: UIButton!
    private var exitButton: UIButton!
    private let shopTitle = UILabel()
    private var categoryControl: UISegmentedControl!
    private var collection: UICollectionView!
    private let detailName = UILabel()
    private let detailInfo = UILabel()
    private var actionButton: UIButton!
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    private var playerName: String {
        get { UserDefaults.standard.string(forKey: "name") ?? "Jugador" }
        set { UserDefaults.standard.set(String(newValue.prefix(14)), forKey: "name") }
    }
    private var roomCode: String {
        let t = (roomField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return t.isEmpty ? "PUBLICA" : String(t.prefix(12))
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    // MARK: - Ciclo de vida
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        if UserDefaults.standard.string(forKey: "name") == nil { playerName = "Jugador\(Int.random(in: 10...99))" }
        setupScene()
        setupHUD()
        setupLobby()
        setupCards()
        setupShop()
        net.onMessage = { [weak self] m in self?.handle(m) }
        net.onOpen = { [weak self] in self?.sendJoin() }
        net.onClose = { [weak self] reason in self?.connectionLost(reason) }
        roomField.text = UserDefaults.standard.string(forKey: "room") ?? ""
        serverField.text = UserDefaults.standard.string(forKey: "server") ?? ""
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

        // Noche navideña
        scene.background.contents = Xmas.sky
        scene.lightingEnvironment.contents = Xmas.sky
        scene.lightingEnvironment.intensity = 1.1
        scene.fogStartDistance = 35
        scene.fogEndDistance = 155
        scene.fogDensityExponent = 1.2
        scene.fogColor = Xmas.horizon

        let cam = SCNCamera()
        cam.fieldOfView = 64
        cam.zNear = 0.1
        cam.zFar = 400
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.bloomIntensity = 0.9
        cam.bloomThreshold = 0.55
        cam.bloomBlurRadius = 10
        cam.vignettingIntensity = 0.35
        cam.vignettingPower = 0.6
        cam.saturation = 1.08
        cam.contrast = 0.08
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 1.4, -4.3)
        scene.rootNode.addChildNode(cameraNode)
        scnView.pointOfView = cameraNode

        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 1150
        sun.color = UIColor(red: 0.78, green: 0.84, blue: 1, alpha: 1) // luz de luna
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
        amb.intensity = 380
        amb.color = UIColor(red: 0.45, green: 0.5, blue: 0.85, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = amb
        scene.rootNode.addChildNode(ambNode)

        // Luz frontal para el lobby (ilumina la cara del personaje)
        let key = SCNLight()
        key.type = .omni
        key.intensity = 900
        key.color = UIColor(red: 1, green: 0.95, blue: 0.9, alpha: 1)
        keyLightNode.light = key
        scene.rootNode.addChildNode(keyLightNode)

        // Plataforma del lobby
        let base = SCNNode(geometry: RunnerNode.cylinder(0.95, 0.2,
                                                         Mat.pbr(UIColor(white: 0.15, alpha: 1), roughness: 0.3, metalness: 0.8)))
        base.position = SCNVector3(0, 0.1, 0)
        podium.addChildNode(base)
        let ringM = Mat.pbr(UIColor.cyan, roughness: 0.2)
        ringM.emission.contents = UIColor(red: 0.1, green: 0.85, blue: 1, alpha: 1)
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.95, pipeRadius: 0.03))
        ring.geometry?.materials = [ringM]
        ring.position = SCNVector3(0, 0.2, 0)
        podium.addChildNode(ring)
        scene.rootNode.addChildNode(podium)

        world = TrackWorld(parent: scene.rootNode)
        scene.rootNode.addChildNode(player)

        // Nieve cayendo
        snowNode.addParticleSystem(Xmas.makeSnowfall())
        scene.rootNode.addChildNode(snowNode)

        // Santa en su trineo cruzando el cielo
        santa.isHidden = true
        scene.rootNode.addChildNode(santa)
    }

    // MARK: - HUD de carrera
    private func setupHUD() {
        swipeView.frame = view.bounds
        swipeView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        swipeView.backgroundColor = .clear
        swipeView.onSwipe = { [weak self] d in self?.handleSwipe(d) }
        swipeView.onTap = { [weak self] in self?.view.endEditing(true) }
        swipeView.onDrag = { [weak self] dx in self?.lobbyYaw += Float(dx) * 0.012 }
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
    }

    // MARK: - Lobby principal
    private func setupLobby() {
        lobbyHUD.frame = view.bounds
        lobbyHUD.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(lobbyHUD)
        let g = view.safeAreaLayoutGuide

        // Perfil (arriba izquierda)
        var pc = UIButton.Configuration.filled()
        pc.baseBackgroundColor = UIColor(white: 0, alpha: 0.45)
        pc.baseForegroundColor = .white
        pc.image = UIImage(systemName: "person.crop.circle.fill",
                           withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .bold))
        pc.imagePadding = 8
        pc.cornerStyle = .capsule
        pc.titleAlignment = .leading
        pc.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 14)
        profileButton = UIButton(configuration: pc)
        profileButton.addTarget(self, action: #selector(editName), for: .touchUpInside)
        profileButton.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(profileButton)

        // Monedas (arriba derecha, también visible en la tienda)
        coinPill.font = .monospacedDigitSystemFont(ofSize: 18, weight: .black)
        coinPill.textColor = UIColor(red: 1, green: 0.88, blue: 0.35, alpha: 1)
        coinPill.backgroundColor = UIColor(white: 0, alpha: 0.5)
        coinPill.layer.cornerRadius = 19
        coinPill.clipsToBounds = true
        coinPill.insets = UIEdgeInsets(top: 9, left: 14, bottom: 9, right: 14)
        coinPill.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(coinPill)

        // Logo
        let logo = UILabel()
        logo.text = "METRO RUSH"
        let base = UIFont.systemFont(ofSize: 44, weight: .black)
        logo.font = UIFont(descriptor: base.fontDescriptor.withSymbolicTraits(.traitItalic) ?? base.fontDescriptor, size: 44)
        logo.textColor = .white
        logo.textAlignment = .center
        logo.layer.shadowColor = UIColor(red: 1, green: 0.4, blue: 0.1, alpha: 1).cgColor
        logo.layer.shadowOpacity = 0.9
        logo.layer.shadowRadius = 10
        logo.layer.shadowOffset = .zero
        logo.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(logo)

        let xmasTag = makeLabel("❄️ EDICIÓN NAVIDEÑA ❄️", size: 15, weight: .heavy)
        xmasTag.textColor = UIColor(red: 0.75, green: 0.9, blue: 1, alpha: 1)
        xmasTag.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(xmasTag)
        NSLayoutConstraint.activate([
            xmasTag.topAnchor.constraint(equalTo: logo.bottomAnchor, constant: 2),
            xmasTag.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])

        // Botones laterales
        let left = UIStackView(arrangedSubviews: [
            tileButton("Tienda", symbol: "cart.fill", action: #selector(openShopTapped)),
            tileButton("Vestidor", symbol: "tshirt.fill", action: #selector(openLockerTapped))
        ])
        left.axis = .vertical
        left.spacing = 14
        left.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(left)

        let right = UIStackView(arrangedSubviews: [
            tileButton("Online", symbol: "globe.americas.fill", action: #selector(openOnline)),
            tileButton("Perfil", symbol: "person.fill", action: #selector(editName))
        ])
        right.axis = .vertical
        right.spacing = 14
        right.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(right)

        // Botón JUGAR
        let play = makeButton("▶︎  JUGAR", color: UIColor(red: 1, green: 0.62, blue: 0.05, alpha: 1),
                              action: #selector(playSolo), height: 74, fontSize: 30)
        play.layer.shadowColor = UIColor(red: 1, green: 0.5, blue: 0, alpha: 1).cgColor
        play.layer.shadowOpacity = 0.8
        play.layer.shadowRadius = 14
        play.layer.shadowOffset = .zero
        play.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(play)

        let hint = makeLabel("Desliza sobre el personaje para girarlo", size: 13, weight: .semibold, alpha: 0.75)
        hint.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(hint)

        menuStatus.font = .systemFont(ofSize: 13, weight: .semibold)
        menuStatus.textColor = UIColor(red: 1, green: 0.8, blue: 0.55, alpha: 1)
        menuStatus.numberOfLines = 0
        menuStatus.textAlignment = .center
        menuStatus.translatesAutoresizingMaskIntoConstraints = false
        lobbyHUD.addSubview(menuStatus)

        NSLayoutConstraint.activate([
            profileButton.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
            profileButton.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 14),
            profileButton.trailingAnchor.constraint(lessThanOrEqualTo: coinPill.leadingAnchor, constant: -8),
            coinPill.centerYAnchor.constraint(equalTo: profileButton.centerYAnchor),
            coinPill.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -14),
            logo.topAnchor.constraint(equalTo: profileButton.bottomAnchor, constant: 14),
            logo.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            left.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 14),
            left.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 30),
            right.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -14),
            right.centerYAnchor.constraint(equalTo: left.centerYAnchor),
            play.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 40),
            play.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -40),
            play.bottomAnchor.constraint(equalTo: hint.topAnchor, constant: -12),
            hint.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hint.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -10),
            menuStatus.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 24),
            menuStatus.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -24),
            menuStatus.bottomAnchor.constraint(equalTo: play.topAnchor, constant: -12)
        ])
    }

    private func tileButton(_ title: String, symbol: String, action: Selector) -> UIButton {
        var c = UIButton.Configuration.filled()
        c.baseBackgroundColor = UIColor(white: 0, alpha: 0.45)
        c.baseForegroundColor = .white
        c.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .bold))
        c.imagePlacement = .top
        c.imagePadding = 6
        c.cornerStyle = .large
        c.attributedTitle = AttributedString(title, attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 13, weight: .heavy)
        ]))
        let b = UIButton(configuration: c)
        b.addTarget(self, action: action, for: .touchUpInside)
        b.widthAnchor.constraint(equalToConstant: 80).isActive = true
        b.heightAnchor.constraint(equalToConstant: 80).isActive = true
        return b
    }

    private func updateProfile() {
        guard var c = profileButton.configuration else { return }
        c.attributedTitle = AttributedString(playerName, attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 16, weight: .heavy)
        ]))
        c.attributedSubtitle = AttributedString("Récord \(UserDefaults.standard.integer(forKey: "best"))",
                                                attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold)
        ]))
        profileButton.configuration = c
    }

    private func updateCoins() {
        coinPill.text = "🪙 \(inv.coins)"
    }

    // MARK: - Tarjetas (online, sala, fin)
    private func setupCards() {
        let (oc, os) = makeCard(bottom: false)
        onlineCard = oc
        os.addArrangedSubview(makeLabel("🌐 JUGAR ONLINE", size: 26, weight: .black))
        os.addArrangedSubview(makeLabel("Usa el mismo servidor y código que tus amigos", size: 14, weight: .semibold, alpha: 0.7))
        styleField(roomField, "Código de sala (ej. AMIGOS)")
        roomField.autocapitalizationType = .allCharacters
        os.addArrangedSubview(roomField)
        styleField(serverField, "Servidor (ej. metro-rush.onrender.com)")
        serverField.keyboardType = .URL
        os.addArrangedSubview(serverField)
        os.addArrangedSubview(makeButton("ENTRAR A SALA", color: UIColor(red: 0.1, green: 0.5, blue: 0.95, alpha: 1), action: #selector(joinOnline)))
        os.addArrangedSubview(makeButton("Cancelar", color: UIColor(white: 1, alpha: 0.15), action: #selector(cancelOnline)))

        let (rc, rs) = makeCard(bottom: true)
        roomCard = rc
        roomTitle.font = .systemFont(ofSize: 26, weight: .black)
        roomTitle.textColor = .white
        roomTitle.textAlignment = .center
        rs.addArrangedSubview(roomTitle)
        roomList.font = .systemFont(ofSize: 16, weight: .semibold)
        roomList.textColor = .white
        roomList.numberOfLines = 0
        rs.addArrangedSubview(roomList)
        startRaceButton = makeButton("🏁  INICIAR CARRERA", color: UIColor(red: 0.15, green: 0.7, blue: 0.3, alpha: 1), action: #selector(startRace))
        rs.addArrangedSubview(startRaceButton)
        rs.addArrangedSubview(makeButton("Salir de la sala", color: UIColor(white: 1, alpha: 0.15), action: #selector(leaveRoom)))

        let (vc, vs) = makeCard(bottom: false)
        overCard = vc
        overTitle.font = .systemFont(ofSize: 34, weight: .black)
        overTitle.textColor = .white
        overTitle.textAlignment = .center
        vs.addArrangedSubview(overTitle)
        overBody.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        overBody.textColor = .white
        overBody.numberOfLines = 0
        overBody.textAlignment = .center
        vs.addArrangedSubview(overBody)
        replayButton = makeButton("↻  OTRA VEZ", color: UIColor(red: 1, green: 0.55, blue: 0.05, alpha: 1), action: #selector(replay))
        vs.addArrangedSubview(replayButton)
        exitButton = makeButton("LOBBY", color: UIColor(white: 1, alpha: 0.15), action: #selector(backToMenu))
        vs.addArrangedSubview(exitButton)
    }

    private func makeCard(bottom: Bool) -> (UIView, UIStackView) {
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
            card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
        ])
        if bottom {
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12).isActive = true
        } else {
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 70).isActive = true
        }
        return (card, stack)
    }

    // MARK: - Tienda / Vestidor
    private func setupShop() {
        let panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
        panel.layer.cornerRadius = 28
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        panel.clipsToBounds = true
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)
        shopPanel = panel

        shopTitle.font = .systemFont(ofSize: 26, weight: .black)
        shopTitle.textColor = .white
        var cc = UIButton.Configuration.plain()
        cc.image = UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 28))
        cc.baseForegroundColor = UIColor(white: 1, alpha: 0.8)
        let close = UIButton(configuration: cc)
        close.addTarget(self, action: #selector(closeShop), for: .touchUpInside)
        let header = UIStackView(arrangedSubviews: [shopTitle, UIView(), close])
        header.axis = .horizontal

        categoryControl = UISegmentedControl(items: Category.allCases.map { $0.title })
        categoryControl.selectedSegmentIndex = 0
        categoryControl.selectedSegmentTintColor = UIColor(red: 1, green: 0.55, blue: 0.05, alpha: 1)
        categoryControl.setTitleTextAttributes([.foregroundColor: UIColor.white,
                                                .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .normal)
        categoryControl.setTitleTextAttributes([.foregroundColor: UIColor.white,
                                                .font: UIFont.systemFont(ofSize: 13, weight: .heavy)], for: .selected)
        categoryControl.addTarget(self, action: #selector(categoryChanged), for: .valueChanged)

        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 104, height: 124)
        layout.minimumLineSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 0, left: 2, bottom: 0, right: 2)
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.register(ItemCell.self, forCellWithReuseIdentifier: ItemCell.reuseId)
        collection.dataSource = self
        collection.delegate = self
        collection.heightAnchor.constraint(equalToConstant: 128).isActive = true

        detailName.font = .systemFont(ofSize: 20, weight: .black)
        detailName.textColor = .white
        detailInfo.font = .systemFont(ofSize: 13, weight: .bold)
        detailInfo.numberOfLines = 2
        let info = UIStackView(arrangedSubviews: [detailName, detailInfo])
        info.axis = .vertical
        info.spacing = 2
        actionButton = makeButton("EQUIPAR", color: .systemGreen, action: #selector(shopAction), height: 52, fontSize: 17)
        actionButton.widthAnchor.constraint(equalToConstant: 170).isActive = true
        let footer = UIStackView(arrangedSubviews: [info, actionButton])
        footer.axis = .horizontal
        footer.spacing = 12
        footer.alignment = .center

        let stack = UIStackView(arrangedSubviews: [header, categoryControl, collection, footer])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10)
        ])
    }

    @objc private func openShopTapped() { openShop(locker: false) }
    @objc private func openLockerTapped() { openShop(locker: true) }

    private func openShop(locker: Bool) {
        lockerMode = locker
        phase = .shop
        shopTitle.text = locker ? "👕 VESTIDOR" : "🛒 TIENDA"
        showOnly(shopPanel)
        lobbyHUD.isHidden = true
        shopCategory = Category(rawValue: categoryControl.selectedSegmentIndex) ?? .character
        selectedItemId = nil
        reloadShop()
    }

    @objc private func categoryChanged() {
        shopCategory = Category(rawValue: categoryControl.selectedSegmentIndex) ?? .character
        selectedItemId = nil
        reloadShop()
    }

    private func reloadShop() {
        shopItems = Catalog.items(in: shopCategory).filter { !lockerMode || inv.owns($0.id) }
        if selectedItemId == nil || !shopItems.contains(where: { $0.id == selectedItemId }) {
            let eq = inv.look.id(for: shopCategory)
            selectedItemId = shopItems.contains(where: { $0.id == eq }) ? eq : shopItems.first?.id
        }
        collection.reloadData()
        if let id = selectedItemId, let idx = shopItems.firstIndex(where: { $0.id == id }) {
            collection.layoutIfNeeded()
            collection.scrollToItem(at: IndexPath(item: idx, section: 0), at: .centeredHorizontally, animated: false)
        }
        updateDetail()
        updateCoins()
    }

    private var selectedItem: ShopItem? {
        guard let id = selectedItemId else { return nil }
        return Catalog.item(id)
    }

    private func updateDetail() {
        guard let item = selectedItem else {
            detailName.text = "Sin artículos"
            detailInfo.text = "Compra cosas en la tienda"
            detailInfo.textColor = .lightGray
            actionButton.isHidden = true
            return
        }
        actionButton.isHidden = false
        detailName.text = item.name
        detailInfo.text = item.rarity.name.uppercased()
        detailInfo.textColor = item.rarity.color
        let equipped = inv.look.id(for: item.category) == item.id
        if equipped {
            actionButton.setTitle("✓ EQUIPADO", for: .normal)
            actionButton.backgroundColor = UIColor(white: 1, alpha: 0.18)
        } else if inv.owns(item.id) {
            actionButton.setTitle("EQUIPAR", for: .normal)
            actionButton.backgroundColor = UIColor(red: 0.15, green: 0.72, blue: 0.3, alpha: 1)
        } else {
            actionButton.setTitle("COMPRAR 🪙 \(item.price)", for: .normal)
            actionButton.backgroundColor = inv.coins >= item.price
                ? UIColor(red: 1, green: 0.55, blue: 0.05, alpha: 1)
                : UIColor(red: 0.45, green: 0.3, blue: 0.2, alpha: 1)
        }
        // Vista previa en el personaje
        let preview = inv.look.with(item)
        if preview != player.look { player.apply(preview) }
    }

    @objc private func shopAction() {
        guard let item = selectedItem else { return }
        if inv.look.id(for: item.category) == item.id { return }
        if inv.owns(item.id) {
            inv.equip(item)
            lightHaptic.impactOccurred()
            player.celebrate()
        } else if inv.buy(item) {
            inv.equip(item)
            notifyHaptic.notificationOccurred(.success)
            player.celebrate()
        } else {
            notifyHaptic.notificationOccurred(.error)
            detailInfo.text = "Te faltan 🪙 \(item.price - inv.coins). ¡Corre para ganar más!"
            detailInfo.textColor = UIColor(red: 1, green: 0.5, blue: 0.4, alpha: 1)
            let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
            a.values = [0, -10, 10, -8, 8, -4, 4, 0]
            a.duration = 0.4
            coinPill.layer.add(a, forKey: "shake")
            return
        }
        collection.reloadData()
        updateDetail()
        updateCoins()
    }

    @objc private func closeShop() {
        if player.look != inv.look { player.apply(inv.look) }
        showMenu()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        shopItems.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ItemCell.reuseId, for: indexPath) as! ItemCell
        let item = shopItems[indexPath.item]
        cell.configure(item, owned: inv.owns(item.id), equipped: inv.look.id(for: item.category) == item.id,
                       selected: item.id == selectedItemId)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        selectedItemId = shopItems[indexPath.item].id
        lightHaptic.impactOccurred(intensity: 0.4)
        collectionView.reloadData()
        updateDetail()
    }

    // MARK: - Helpers de UI
    private func makeLabel(_ text: String, size: CGFloat, weight: UIFont.Weight, alpha: CGFloat = 1) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = UIColor(white: 1, alpha: alpha)
        l.textAlignment = .center
        l.numberOfLines = 0
        return l
    }

    private func makeButton(_ title: String, color: UIColor, action: Selector,
                            height: CGFloat = 54, fontSize: CGFloat = 19) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.setTitleColor(UIColor(white: 1, alpha: 0.4), for: .disabled)
        b.titleLabel?.font = .systemFont(ofSize: fontSize, weight: .heavy)
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.titleLabel?.minimumScaleFactor = 0.7
        b.backgroundColor = color
        b.layer.cornerRadius = 16
        b.heightAnchor.constraint(equalToConstant: height).isActive = true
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

    /// Muestra solo la tarjeta indicada (o ninguna).
    private func showOnly(_ card: UIView?) {
        for c in [onlineCard, roomCard, overCard, shopPanel] { c?.isHidden = (c !== card) }
        lobbyHUD.isHidden = !(phase == .menu)
        coinPill.isHidden = !(phase == .menu || phase == .shop)
        swipeView.dragMode = isShowcase
    }

    @objc private func editName() {
        let a = UIAlertController(title: "Tu nombre", message: "Así te verán los demás en las salas online.", preferredStyle: .alert)
        a.addTextField { [weak self] tf in
            tf.text = self?.playerName
            tf.autocapitalizationType = .words
            tf.clearButtonMode = .whileEditing
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.addAction(UIAlertAction(title: "Guardar", style: .default) { [weak self, weak a] _ in
            let t = (a?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { self?.playerName = t }
            self?.updateProfile()
        })
        present(a, animated: true)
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
        case .menu, .shop, .online, .room, .dead:
            break
        }

        let showcase = isShowcase
        podium.isHidden = !showcase
        keyLightNode.isHidden = !showcase
        podium.position = SCNVector3(0, 0, -dist)
        player.position = SCNVector3(px, py + (showcase ? 0.2 : 0), -dist)
        if showcase {
            player.eulerAngles.y = lobbyYaw
        } else {
            player.eulerAngles.y += (0 - player.eulerAngles.y) * min(1, dt * 10)
        }
        player.setTrail(showcase || phase == .running)

        let runAnim: Float = phase == .running ? speed : 0
        player.animate(dt: dt, runSpeed: runAnim, airborne: py > 0.05,
                       sliding: slideTimer > 0 && phase == .running)
        updateCamera(dt)
        updateGhosts(dt)
        updateChristmas(dt)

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
        let target: SIMD3<Float>
        let look: SIMD3<Float>
        switch phase {
        case .menu, .online:
            target = SIMD3<Float>(0, 1.35, -dist - 4.4)
            look = SIMD3<Float>(0, 1.0, -dist)
        case .shop, .room:
            target = SIMD3<Float>(0, 1.3, -dist - 4.6)
            look = SIMD3<Float>(0, 0.25, -dist)
        default:
            target = SIMD3<Float>(px * 0.55, 3.9 + py * 0.45, -dist + 7.2)
            look = SIMD3<Float>(px * 0.35, 1.3 + py * 0.3, -dist - 8)
        }
        let k = min(1, dt * (isShowcase ? 5 : 8))
        var p = cameraNode.simdPosition
        p += (target - p) * k
        if shake > 0 {
            shake -= dt
            p += SIMD3<Float>(Float.random(in: -1...1), Float.random(in: -1...1), 0) * max(shake, 0) * 0.5
        }
        cameraNode.simdPosition = p
        cameraNode.simdLook(at: look, up: SIMD3<Float>(0, 1, 0), localFront: SIMD3<Float>(0, 0, -1))

        keyLightNode.position = SCNVector3(1.4, 2.6, -dist - 3.2)
        let focus = SIMD3<Float>(px, 0, -dist - 10)
        sunNode.simdPosition = focus + SIMD3<Float>(14, 30, 10)
        sunNode.simdLook(at: focus, up: SIMD3<Float>(0, 1, 0), localFront: SIMD3<Float>(0, 0, -1))
    }

    private func updateChristmas(_ dt: Float) {
        Xmas.animateLights(CACurrentMediaTime())

        // La nieve se genera delante de la cámara
        let cp = cameraNode.position
        let forward: Float = isShowcase ? 1 : -1
        snowNode.position = SCNVector3(cp.x, cp.y + 9, cp.z + forward * 28)

        // Santa cruza el cielo cada ~18 s, alternando dirección
        santaT += dt
        let flyTime: Float = 11
        if santaT > 18 {
            santaT = 0
            santaDir = -santaDir
        }
        let u = santaT / flyTime
        santa.isHidden = u > 1
        guard u <= 1 else { return }
        let span: Float = isShowcase ? 38 : 48
        let x = (-span + 2 * span * u) * santaDir
        let bob = sin(santaT * 1.6) * 0.8
        let y: Float = isShowcase ? 15 + bob : 27 + bob
        let z: Float = isShowcase ? -dist + 55 : -dist - 90
        let sc: Float = isShowcase ? 1.3 : 2.2
        santa.scale = SCNVector3(sc, sc, sc)
        santa.position = SCNVector3(x, y, z)
        santa.eulerAngles = SCNVector3(0, santaDir > 0 ? 0 : .pi, sin(santaT * 1.6) * 0.06 + 0.08)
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
        showOnly(nil)
        setHUD(visible: false)
        centerLabel.alpha = 0
        if player.look != inv.look { player.apply(inv.look) }
        resetRunner()
        world.reset(seed: 7)
        world.update(playerDist: 0)
        updateCoins()
        updateProfile()
    }

    private func startRun(seed: UInt64) {
        view.endEditing(true)
        resetRunner()
        world.reset(seed: seed)
        world.update(playerDist: 0)
        phase = .countdown
        showOnly(nil)
        setHUD(visible: true)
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
        inv.add(coins)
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
        return "Distancia: \(Int(dist)) m\nPuntaje: \(score)   ·   Récord: \(best)\n+\(coins) 🪙   (total \(inv.coins))"
    }

    private func configureOverCard() {
        if online {
            replayButton.setTitle("🏁  REVANCHA", for: .normal)
            exitButton.setTitle("Volver a la sala", for: .normal)
            replayButton.isEnabled = !roomRacing
        } else {
            replayButton.setTitle("↻  OTRA VEZ", for: .normal)
            exitButton.setTitle("LOBBY", for: .normal)
            replayButton.isEnabled = true
        }
        replayButton.alpha = replayButton.isEnabled ? 1 : 0.5
    }

    // MARK: - Acciones
    @objc private func playSolo() {
        if online { net.close(); online = false }
        clearGhosts()
        startRun(seed: UInt64.random(in: 1...UInt64.max))
    }

    @objc private func openOnline() {
        phase = .online
        menuStatus.text = ""
        showOnly(onlineCard)
    }

    @objc private func cancelOnline() {
        view.endEditing(true)
        showMenu()
    }

    @objc private func joinOnline() {
        view.endEditing(true)
        UserDefaults.standard.set(roomField.text, forKey: "room")
        UserDefaults.standard.set(serverField.text, forKey: "server")
        guard let url = NetClient.normalize(serverField.text ?? "") else {
            showMenu()
            menuStatus.text = "Escribe la dirección de tu servidor en Online (mira el README)."
            return
        }
        online = true
        myId = -1
        lobbyPlayers = []
        roomRacing = false
        clearGhosts()
        enterRoom()
        roomList.text = "Conectando a \(url.host ?? "servidor")…\n(Si el servidor gratuito estaba dormido puede tardar hasta 1 minuto)"
        startRaceButton.isEnabled = false
        startRaceButton.alpha = 0.5
        net.connect(url)
    }

    private func enterRoom() {
        phase = .room
        if player.look != inv.look { player.apply(inv.look) }
        resetRunner()
        world.reset(seed: 7)
        world.update(playerDist: 0)
        setHUD(visible: false)
        centerLabel.alpha = 0
        roomTitle.text = "Sala \(roomCode)"
        showOnly(roomCard)
        refreshRoom()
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
            clearGhosts()
            enterRoom()
        } else {
            clearGhosts()
            showMenu()
        }
    }

    // MARK: - Red
    private func sendJoin() {
        net.send(["t": "join", "room": roomCode, "name": playerName, "look": inv.look.dict])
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
        let msg = "⚠️ Sin conexión con el servidor (\(reason)). Revisa la dirección; si usas Render gratis, espera ~1 min y vuelve a intentar."
        switch phase {
        case .room:
            showMenu()
        case .dead:
            configureOverCard()
        default:
            break
        }
        menuStatus.text = msg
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
            refreshRoom()
        case "start":
            guard online, phase == .room || phase == .dead else { return }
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
            showMenu()
            menuStatus.text = "⚠️ " + msg
        default:
            break
        }
    }

    private func refreshRoom() {
        var lines = lobbyPlayers.map { p -> String in
            let name = p["name"] as? String ?? "?"
            let id = (p["id"] as? NSNumber)?.intValue ?? -1
            let look = Look(dict: p["look"] as? [String: Any])
            let icon = Catalog.item(look.character)?.icon ?? "🧑"
            return "\(icon) " + name + (id == myId ? "  (tú)" : "")
        }
        if lines.isEmpty { lines = ["Conectando…"] }
        var text = "Jugadores (\(lobbyPlayers.count)/8):\n" + lines.joined(separator: "\n")
        if roomRacing {
            text += "\n\n⏳ Hay una carrera en curso. Espera a que termine."
        } else if lobbyPlayers.count < 2 && !lobbyPlayers.isEmpty {
            text += "\n\nComparte el código «\(roomCode)» con tus amigos. Puedes iniciar aunque estés solo."
        }
        roomList.text = text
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
            let g = ghosts[id] ?? makeGhost(id: id, name: name, look: Look(dict: p["look"] as? [String: Any]))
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

    private func makeGhost(id: Int, name: String, look: Look) -> Ghost {
        let node = RunnerNode(look: look)
        node.opacity = 0.65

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
        holder.position = SCNVector3(0, 2.45, 0)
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
            g.node.setTrail(g.alive && g.speed > 0)
            g.node.animate(dt: dt, runSpeed: g.alive ? g.speed : 0, airborne: g.y > 0.05, sliding: g.sliding)
            g.node.opacity = g.alive ? 0.65 : 0.3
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
            if let first = ranking.first, (first["id"] as? NSNumber)?.intValue == myId, ranking.count > 1 {
                overTitle.text = "¡GANASTE! 🏆"
                inv.add(100)
                lines.append("\n🎁 Premio de ganador: +100 🪙")
            } else {
                overTitle.text = "FIN DE LA CARRERA"
            }
            overBody.text = summary() + "\n\n🏁 RESULTADO\n" + lines.joined(separator: "\n")
            configureOverCard()
        }
        refreshRoom()
    }
}
