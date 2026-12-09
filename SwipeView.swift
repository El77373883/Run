import UIKit

/// Detecta deslizamientos rápidos (más sensible que UISwipeGestureRecognizer).
final class SwipeView: UIView {
    enum Direction { case left, right, up, down }
    var onSwipe: ((Direction) -> Void)?
    var onTap: (() -> Void)?

    private var start: CGPoint?
    private var fired = false

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        start = touches.first?.location(in: self)
        fired = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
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
