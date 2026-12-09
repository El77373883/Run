import UIKit

/// Detecta deslizamientos rápidos (más sensible que UISwipeGestureRecognizer).
final class SwipeView: UIView {
    enum Direction { case left, right, up, down }
    var onSwipe: ((Direction) -> Void)?
    var onTap: (() -> Void)?
    /// En el lobby: arrastrar horizontal gira al personaje.
    var dragMode = false
    var onDrag: ((CGFloat) -> Void)?
    private var last: CGPoint?

    private var start: CGPoint?
    private var fired = false

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        start = touches.first?.location(in: self)
        last = start
        fired = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if dragMode, let l = last, let p = touches.first?.location(in: self) {
            onDrag?(p.x - l.x)
            last = p
            if let s = start, abs(p.x - s.x) > 8 { fired = true }
            return
        }
        guard let s = start, !fired, let p = touches.first?.location(in: self) else { return }
        let dx = p.x - s.x, dy = p.y - s.y
        if max(abs(dx), abs(dy)) > 22 {
            fired = true
            if abs(dx) > abs(dy) {
                onSwipe?(dx > 0 ? .right : .left)
            } else {
                onSwipe?(dy > 0 ? .down : .up)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if !fired { onTap?() }
        start = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        start = nil
    }
}

/// Etiqueta con margen interno.
final class PaddedLabel: UILabel {
    var insets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right, height: s.height + insets.top + insets.bottom)
    }
}

/// Vista contenedora que deja pasar los toques que no caen sobre sus botones.
final class PassthroughView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        return v === self ? nil : v
    }
}

/// Tarjeta de artículo en la tienda / vestidor.
final class ItemCell: UICollectionViewCell {
    static let reuseId = "ItemCell"
    private let icon = UILabel()
    private let name = UILabel()
    private let status = UILabel()
    private let bar = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 16
        contentView.clipsToBounds = true
        icon.font = .systemFont(ofSize: 44)
        icon.textAlignment = .center
        name.font = .systemFont(ofSize: 13, weight: .heavy)
        name.textColor = .white
        name.textAlignment = .center
        name.adjustsFontSizeToFitWidth = true
        name.minimumScaleFactor = 0.7
        status.font = .systemFont(ofSize: 12, weight: .bold)
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        [icon, name, status, bar].forEach { contentView.addSubview($0) }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = contentView.bounds.width, h = contentView.bounds.height
        icon.frame = CGRect(x: 0, y: 10, width: w, height: 56)
        name.frame = CGRect(x: 6, y: 70, width: w - 12, height: 18)
        status.frame = CGRect(x: 6, y: 92, width: w - 12, height: 18)
        bar.frame = CGRect(x: 0, y: h - 6, width: w, height: 6)
    }

    func configure(_ item: ShopItem, owned: Bool, equipped: Bool, selected: Bool) {
        icon.text = item.icon
        name.text = item.name
        bar.backgroundColor = item.rarity.color
        contentView.backgroundColor = item.rarity.color.withAlphaComponent(0.22)
        contentView.layer.borderWidth = selected ? 3 : 1
        contentView.layer.borderColor = (selected ? UIColor.white : UIColor(white: 1, alpha: 0.15)).cgColor
        if equipped {
            status.text = "✓ EQUIPADO"
            status.textColor = UIColor(red: 0.4, green: 1, blue: 0.5, alpha: 1)
        } else if owned {
            status.text = "TUYO"
            status.textColor = UIColor(white: 1, alpha: 0.8)
        } else {
            status.text = "🪙 \(item.price)"
            status.textColor = UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1)
        }
    }
}
