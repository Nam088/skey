import AppKit
import SwiftUI

enum SKeyIcon {
    // A single 24-unit drawing grid for SwiftUI and AppKit template images.
    static func image(_ name: String, size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.translateBy(x: rect.minX, y: rect.minY)
            context.scaleBy(x: rect.width / 24, y: rect.height / 24)
            let ink = CGColor(gray: 0, alpha: 1)
            if let silhouette = silhouette(for: name) {
                context.setFillColor(ink)
                context.addPath(silhouette)
                context.fillPath(using: .evenOdd)
                return true
            }
            context.setStrokeColor(ink)
            context.setLineWidth(2.05)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.addPath(path(for: name))
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }

    // Cutouts stay transparent so glyphs inherit the control's tint in either appearance.
    private static func silhouette(for name: String) -> CGPath? {
        let path = CGMutablePath()

        func polygon(_ points: (CGFloat, CGFloat)...) {
            path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
        }

        func pill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat = 1) {
            path.addRoundedRect(
                in: CGRect(x: x, y: y, width: width, height: height),
                cornerWidth: radius,
                cornerHeight: radius
            )
        }

        func disc(_ x: CGFloat, _ y: CGFloat, _ diameter: CGFloat) {
            path.addEllipse(in: CGRect(x: x, y: y, width: diameter, height: diameter))
        }

        switch name {
        case "keyboard", "keyboard.fill":
            pill(2, 4.5, 20, 15, radius: 4)
            for y: CGFloat in [8, 11.5] {
                for x: CGFloat in [5, 9, 13, 17] {
                    pill(x, y, 2, 2, radius: 0.65)
                }
            }
            pill(7, 15, 10, 1.75)
        case "doc.on.clipboard", "doc.on.clipboard.fill", "arrow.right.doc.on.clipboard":
            pill(4, 5, 16, 17, radius: 4)
            pill(8, 2, 8, 2, radius: 1)
            pill(8, 9, 8, 1.75)
            pill(8, 13, 8, 1.75)
            pill(8, 17, 5, 1.75)
        case "bolt.fill":
            polygon((13, 2), (4, 13), (10, 13), (9, 22), (20, 10), (14, 10), (15, 2))
        case "character.book.closed.fill":
            pill(4, 2, 16, 20, radius: 4)
            polygon((8, 14), (11, 6), (13, 6), (16, 14), (14, 14), (13.2, 12), (10.8, 12), (10, 14))
            polygon((11.5, 10.5), (12.5, 10.5), (12, 8.9))
            pill(7, 17, 10, 1.5)
        case "sparkles", "sparkles.rectangle.stack.fill":
            polygon((10, 3), (12.6, 8.4), (18, 11), (12.6, 13.6), (10, 19), (7.4, 13.6), (2, 11), (7.4, 8.4))
            polygon((19, 2), (20, 4.8), (23, 6), (20, 7.2), (19, 10), (18, 7.2), (15, 6), (18, 4.8))
            disc(17.5, 15.5, 3.5)
        case "slider.horizontal.3", "gearshape.fill", "gearshape.2.fill":
            for (y, x): (CGFloat, CGFloat) in [(5, 7), (12, 15), (19, 10)] {
                pill(2, y - 1, x - 5, 2)
                pill(x + 3, y - 1, 19 - x, 2)
                disc(x - 2.5, y - 2.5, 5)
            }
        case "info.circle.fill":
            disc(2, 2, 20)
            disc(10.7, 6, 2.6)
            pill(10.9, 10, 2.2, 8)
        case "checkmark.circle.fill":
            disc(2, 2, 20)
            polygon((6.4, 12.1), (8, 10.5), (10.7, 13.2), (16, 7.9), (17.6, 9.5), (10.7, 16.4))
        case "plus.circle", "plus.circle.fill":
            disc(2, 2, 20)
            polygon((11, 6.5), (13, 6.5), (13, 11), (17.5, 11), (17.5, 13), (13, 13), (13, 17.5), (11, 17.5), (11, 13), (6.5, 13), (6.5, 11), (11, 11))
        case "xmark.circle.fill":
            disc(2, 2, 20)
            polygon((7, 8.5), (8.5, 7), (12, 10.5), (15.5, 7), (17, 8.5), (13.5, 12), (17, 15.5), (15.5, 17), (12, 13.5), (8.5, 17), (7, 15.5), (10.5, 12))
        case "doc.fill", "doc.text", "doc.text.fill":
            polygon((5, 2), (14, 2), (20, 8), (20, 22), (5, 22))
            polygon((14, 3.8), (18.2, 8), (14, 8))
            pill(8, 11, 9, 1.65)
            pill(8, 15, 7, 1.65)
        case "trash", "trash.fill":
            pill(9, 3, 6, 2)
            pill(4, 6, 16, 2)
            polygon((6, 9.5), (18, 9.5), (16.7, 21), (7.3, 21))
            pill(9.5, 12, 1.5, 6.5)
            pill(13, 12, 1.5, 6.5)
        case "play.fill":
            polygon((6, 3), (21, 12), (6, 21))
        case "pin.fill":
            polygon((7, 3), (17, 3), (16, 9), (19, 13), (19, 15), (13, 15), (13, 20), (12, 22), (11, 20), (11, 15), (5, 15), (5, 13), (8, 9))
        default:
            return nil
        }

        return path
    }

    private static func path(for name: String) -> CGPath {
        let path = CGMutablePath()

        func line(_ points: (CGFloat, CGFloat)...) {
            guard let first = points.first else { return }
            path.move(to: CGPoint(x: first.0, y: first.1))
            for (x, y) in points.dropFirst() {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }

        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat = 2) {
            path.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h), cornerWidth: radius, cornerHeight: radius)
        }

        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            path.addEllipse(in: CGRect(x: x, y: y, width: w, height: h))
        }

        func dot(_ x: CGFloat, _ y: CGFloat) {
            oval(x - 0.45, y - 0.45, 0.9, 0.9)
        }

        func circle() { oval(3, 3, 18, 18) }
        func check() { line((7, 12), (10, 15), (17, 8)) }
        func cross() {
            line((8, 8), (16, 16))
            line((16, 8), (8, 16))
        }
        func plus() {
            line((7, 12), (17, 12))
            line((12, 7), (12, 17))
        }
        func textLines() {
            line((6, 8), (18, 8))
            line((6, 12), (15, 12))
            line((6, 16), (12, 16))
        }
        func trash() {
            line((6, 7), (18, 7))
            line((8, 7), (9, 19), (15, 19), (16, 7))
            line((10, 7), (10, 5), (14, 5), (14, 7))
        }
        func document() {
            line((6, 3), (14, 3), (19, 8), (19, 21), (6, 21), (6, 3))
            line((14, 3), (14, 8), (19, 8))
            line((9, 12), (16, 12))
            line((9, 16), (15, 16))
        }
        func arrow(_ direction: String) {
            switch direction {
            case "left":
                line((18, 12), (6, 12), (10, 8))
                line((6, 12), (10, 16))
            case "up":
                line((12, 18), (12, 6), (8, 10))
                line((12, 6), (16, 10))
            case "down":
                line((12, 6), (12, 18), (8, 14))
                line((12, 18), (16, 14))
            default:
                line((6, 12), (18, 12), (14, 8))
                line((18, 12), (14, 16))
            }
        }

        switch name {
        case "magnifyingglass", "doc.text.magnifyingglass":
            oval(4, 4, 11, 11)
            line((14, 14), (20, 20))
        case "plus", "plus.circle", "plus.circle.fill":
            if name != "plus" { circle() }
            plus()
        case "checkmark", "checkmark.circle", "checkmark.circle.fill":
            if name != "checkmark" { circle() }
            check()
        case "xmark.circle.fill", "xmark.app", "xmark.app.fill":
            if name.hasPrefix("xmark.app") { box(3, 3, 18, 18) } else { circle() }
            cross()
        case "ellipsis.circle":
            circle()
            for x: CGFloat in [7, 12, 17] { dot(x, 12) }
        case "chevron.right":
            line((9, 6), (15, 12), (9, 18))
        case "chevron.up":
            line((6, 15), (12, 9), (18, 15))
        case "chevron.down":
            line((6, 9), (12, 15), (18, 9))
        case "chevron.up.chevron.down":
            line((8, 9), (12, 5), (16, 9))
            line((8, 15), (12, 19), (16, 15))
        case "arrow.right", "arrow.right.circle.fill":
            if name.contains("circle") { circle() }
            arrow("right")
        case "arrow.down.circle.fill":
            circle()
            arrow("down")
        case "arrow.up.forward.app.fill":
            line((12, 5), (5, 5), (5, 19), (19, 19), (19, 12))
            line((12, 12), (20, 4), (15, 4))
            line((20, 4), (20, 9))
        case "arrow.left.arrow.right":
            line((5, 8), (19, 8), (16, 5))
            line((19, 16), (5, 16), (8, 19))
        case "arrow.up.left.and.arrow.down.right":
            line((10, 10), (5, 5), (5, 9))
            line((5, 5), (9, 5))
            line((14, 14), (19, 19), (19, 15))
            line((19, 19), (15, 19))
        case "arrow.down.right.and.arrow.up.left":
            line((5, 5), (10, 10), (10, 6))
            line((10, 10), (6, 10))
            line((19, 19), (14, 14), (14, 18))
            line((14, 14), (18, 14))
        case "arrow.clockwise", "arrow.clockwise.circle.fill", "arrow.counterclockwise", "arrow.counterclockwise.circle.fill", "arrow.triangle.2.circlepath":
            let reverse = name.hasPrefix("arrow.counterclockwise")
            let transform = CGAffineTransform(translationX: 24, y: 0).scaledBy(x: -1, y: 1)
            let arc = CGMutablePath()
            arc.addArc(center: CGPoint(x: 12, y: 12), radius: 7.5, startAngle: -.pi / 4, endAngle: -.pi * 1.9, clockwise: true)
            if reverse {
                path.addPath(arc, transform: transform)
                line((5, 5), (5, 10), (10, 10))
            } else {
                path.addPath(arc)
                line((19, 5), (19, 10), (14, 10))
            }
        case "trash", "trash.fill", "trash.circle", "trash.circle.fill":
            if name.contains("circle") { oval(2, 2, 20, 20) }
            trash()
        case "pencil", "pencil.and.outline":
            line((5, 15), (16, 4), (20, 8), (9, 19), (4, 20), (5, 15), (9, 19))
            line((13, 7), (17, 11))
        case "doc.on.doc":
            box(8, 7, 12, 13)
            line((5, 16), (4, 16), (4, 4), (16, 4))
        case "doc.on.clipboard", "doc.on.clipboard.fill", "arrow.right.doc.on.clipboard":
            line((9, 5), (5, 5), (5, 21), (19, 21), (19, 5), (15, 5))
            box(9, 3, 6, 4, 1)
            line((8, 11), (16, 11))
            line((8, 15), (14, 15))
        case "doc.fill", "doc.text", "doc.text.fill", "arrow.up.doc.fill":
            document()
        case "keyboard", "keyboard.fill":
            box(3, 5, 18, 14)
            for y: CGFloat in [9, 12] {
                for x: CGFloat in [7, 10.3, 13.7, 17] { dot(x, y) }
            }
            line((8, 15), (16, 15))
        case "pin", "pin.fill", "pin.slash", "pin.slash.fill", "pin.circle.fill":
            line((8, 4), (16, 4), (15, 10), (18, 14), (6, 14), (9, 10), (8, 4))
            line((12, 14), (12, 21))
            if name.hasPrefix("pin.slash") { line((4, 4), (20, 20)) }
            if name == "pin.fill" { line((10, 8), (14, 8)); line((9, 12), (15, 12)) }
        case "lock.fill", "lock.open.fill":
            box(6, 11, 12, 9)
            line((9, 11), (9, 7), (11, 4), (14, 4), (16, 7), (16, name == "lock.fill" ? 11 : 8))
            dot(12, 15)
        case "lock.shield", "lock.shield.fill":
            line((12, 3), (20, 6), (19, 14), (16, 18), (12, 21), (8, 18), (5, 14), (4, 6), (12, 3))
            check()
        case "eye", "eye.fill", "eye.slash":
            line((3, 12), (7, 8), (12, 6), (17, 8), (21, 12), (17, 16), (12, 18), (7, 16), (3, 12))
            oval(9, 9, 6, 6)
            if name == "eye.slash" { line((4, 4), (20, 20)) }
        case "globe", "globe.asia.australia.fill":
            circle()
            oval(8, 3, 8, 18)
            line((4, 9), (20, 9))
            line((4, 15), (20, 15))
        case "bolt.fill":
            line((13, 3), (5, 13), (11, 13), (10, 21), (19, 10), (13, 10), (13, 3))
        case "sparkles", "sparkles.rectangle.stack.fill":
            line((10, 4), (12, 9), (17, 11), (12, 13), (10, 18), (8, 13), (3, 11), (8, 9), (10, 4))
            line((18, 3), (18, 7))
            line((16, 5), (20, 5))
            line((18, 15), (18, 21))
            line((15, 18), (21, 18))
        case "exclamationmark.triangle.fill":
            line((12, 4), (21, 20), (3, 20), (12, 4))
            line((12, 10), (12, 14))
            dot(12, 17)
        case "photo", "photo.fill", "photo.badge.exclamationmark":
            box(4, 5, 16, 14)
            oval(7, 8, 3, 3)
            line((5, 17), (10, 13), (13, 16), (17, 11), (20, 15))
            if name == "photo.badge.exclamationmark" { line((21, 3), (21, 7)); dot(21, 10) }
        case "link":
            box(3, 8, 10, 8, 4)
            box(11, 8, 10, 8, 4)
        case "play.fill", "stop":
            if name == "stop" { box(6, 6, 12, 12) }
            else { line((7, 4), (20, 12), (7, 20), (7, 4)) }
        case "sidebar.right":
            box(3, 5, 18, 14)
            line((15, 5), (15, 19))
        case "square.stack.3d.up":
            box(6, 3, 14, 12)
            line((3, 8), (3, 18), (17, 18))
            line((6, 21), (20, 21))
        case "app.dashed", "app.badge", "app.badge.fill":
            box(4, 4, 16, 16, 4)
            box(8, 8, 8, 8, 1)
        case "tag.fill":
            line((4, 4), (12, 4), (20, 12), (12, 20), (4, 12), (4, 4))
            dot(8, 8)
        case "folder.badge.gearshape", "questionmark.folder":
            line((3, 7), (9, 7), (11, 9), (21, 9), (21, 19), (3, 19), (3, 7))
            if name == "questionmark.folder" {
                line((10, 12), (13, 12), (14, 13), (12, 15))
                dot(12, 17)
            } else {
                oval(9, 11, 6, 6)
                dot(12, 14)
            }
        case "gearshape.fill", "gearshape.2.fill", "slider.horizontal.3":
            for (y, x): (CGFloat, CGFloat) in [(6, 9), (12, 15), (18, 11)] {
                line((4, y), (x - 2, y))
                oval(x - 2, y - 2, 4, 4)
                line((x + 2, y), (20, y))
            }
        case "info.circle.fill":
            circle()
            dot(12, 7)
            line((12, 11), (12, 17))
        case "apple.logo":
            line((12, 8), (9, 6), (5, 7), (4, 11), (6, 17), (9, 20), (12, 19), (15, 20), (18, 17), (20, 12), (18, 8), (15, 7), (12, 8))
            line((12, 6), (15, 3))
        case "text.bubble", "text.bubble.fill", "character.bubble.fill", "checkmark.bubble.fill":
            line((4, 5), (20, 5), (20, 16), (10, 16), (6, 20), (6, 16), (4, 16), (4, 5))
            line((8, 9), (16, 9))
            line((8, 12), (14, 12))
        case "character.book.closed.fill":
            box(5, 3, 14, 18)
            line((5, 16), (19, 16))
            line((9, 13), (12, 6), (15, 13))
            line((10, 11), (14, 11))
        case "character.textbox", "textformat.abc", "textformat.abc.dottedunderline", "character.cursor.ibeam":
            box(3, 5, 18, 14)
            line((8, 16), (12, 8), (16, 16))
            line((10, 13), (14, 13))
        case "text.viewfinder":
            line((3, 8), (3, 4), (8, 4))
            line((16, 4), (21, 4), (21, 8))
            line((3, 16), (3, 20), (8, 20))
            line((16, 20), (21, 20), (21, 16))
            line((7, 10), (17, 10))
            line((7, 14), (15, 14))
        case "text.badge.xmark":
            line((4, 7), (16, 7))
            line((4, 11), (14, 11))
            line((4, 15), (8, 15))
            line((13, 14), (19, 20))
            line((19, 14), (13, 20))
        case "key", "key.fill":
            oval(4, 4, 9, 9)
            line((12, 12), (20, 20), (20, 16))
            line((17, 17), (17, 14))
        case "flag.circle.fill":
            circle()
            line((8, 17), (8, 7), (16, 7), (14, 10), (16, 13), (8, 13))
        case "accessibility.fill":
            circle()
            dot(12, 7)
            line((7, 10), (12, 11), (17, 10))
            line((12, 11), (12, 14), (9, 17))
            line((12, 14), (15, 17))
        case "eraser.fill":
            line((4, 14), (13, 5), (20, 12), (13, 19), (9, 19), (4, 14))
            line((9, 9), (17, 17))
            line((13, 19), (20, 19))
        case "wrench.and.screwdriver.fill":
            line((4, 17), (13, 8), (13, 5), (16, 3), (16, 7), (20, 7), (18, 10), (15, 10), (6, 19), (4, 17))
            line((5, 4), (9, 8))
            line((14, 14), (20, 20))
        case "paintpalette", "paintpalette.fill":
            oval(3, 4, 18, 15)
            dot(8, 9)
            dot(12, 8)
            dot(16, 10)
            oval(12, 13, 4, 4)
        case "curlybraces":
            line((9, 4), (7, 5), (7, 10), (5, 12), (7, 14), (7, 19), (9, 20))
            line((15, 4), (17, 5), (17, 10), (19, 12), (17, 14), (17, 19), (15, 20))
        case "line.3.horizontal", "text.alignleft", "line.3.horizontal.decrease.circle", "list.bullet.rectangle.portrait.fill", "list.number", "text.quote", "text.badge.plus":
            textLines()
        case "circle.hexagongrid.fill":
            for (x, y): (CGFloat, CGFloat) in [(7, 7), (17, 7), (12, 12), (7, 17), (17, 17)] {
                oval(x - 2, y - 2, 4, 4)
            }
        case "moon.fill":
            line((13, 3), (7, 5), (4, 10), (4, 15), (8, 19), (14, 20), (20, 16), (15, 15), (11, 11), (11, 7), (13, 3))
        case "sun.max.fill":
            oval(8, 8, 8, 8)
            line((12, 3), (12, 5))
            line((12, 19), (12, 21))
            line((3, 12), (5, 12))
            line((19, 12), (21, 12))
            line((5, 5), (7, 7))
            line((17, 17), (19, 19))
            line((17, 7), (19, 5))
            line((5, 19), (7, 17))
        case "textformat.size", "textformat.size.larger", "textformat.size.smaller", "character":
            line((4, 18), (10, 5), (16, 18))
            line((6, 14), (14, 14))
            if name != "character" {
                line((16, 13), (19, 13))
                if name == "textformat.size.larger" { line((17.5, 11.5), (17.5, 14.5)) }
            }
        case "arrow.triangle.swap":
            line((4, 8), (19, 8), (16, 5))
            line((19, 16), (4, 16), (7, 19))
        case "arrow.up.arrow.down":
            line((8, 18), (8, 6), (5, 9))
            line((8, 6), (11, 9))
            line((16, 6), (16, 18), (13, 15))
            line((16, 18), (19, 15))
        case "square.and.arrow.up.fill", "square.and.arrow.down.fill":
            line((7, 13), (5, 13), (5, 21), (19, 21), (19, 13), (17, 13))
            if name.contains("up") {
                line((12, 16), (12, 3), (8, 7))
                line((12, 3), (16, 7))
            } else {
                line((12, 3), (12, 16), (8, 12))
                line((12, 16), (16, 12))
            }
        case "command", "command.circle.fill":
            box(8, 8, 8, 8, 0)
            for (x, y): (CGFloat, CGFloat) in [(4, 4), (16, 4), (4, 16), (16, 16)] {
                box(x, y, 4, 4, 1)
            }
        case "terminal.fill":
            box(3, 5, 18, 14)
            line((7, 9), (10, 12), (7, 15))
            line((13, 15), (17, 15))
        case "macwindow", "internaldrive.fill":
            box(3, 5, 18, 14)
            line((3, 10), (21, 10))
            dot(6, 7.5)
        case "cpu.fill":
            box(6, 6, 12, 12)
            box(9, 9, 6, 6, 1)
            for coordinate: CGFloat in [8, 12, 16] {
                line((coordinate, 3), (coordinate, 6))
                line((coordinate, 18), (coordinate, 21))
                line((3, coordinate), (6, coordinate))
                line((18, coordinate), (21, coordinate))
            }
        case "power.circle.fill":
            path.addArc(center: CGPoint(x: 12, y: 12), radius: 8, startAngle: -.pi / 4, endAngle: .pi * 1.25, clockwise: false)
            line((12, 3), (12, 11))
        case "ant.fill":
            oval(9, 4, 6, 5)
            oval(8, 9, 8, 11)
            for y: CGFloat in [10, 13, 16] {
                line((4, y - 2), (8, y))
                line((16, y), (20, y - 2))
            }
        case "hand.raised.fill":
            line((7, 13), (7, 7), (9, 7), (9, 4), (12, 4), (12, 7), (15, 7), (15, 9), (18, 9), (18, 16), (15, 20), (9, 20), (4, 13), (6, 11), (7, 13))
        default:
            // Generic category marker for metadata without a dedicated drawing.
            box(5, 5, 14, 14, 4)
            dot(12, 12)
        }
        return path
    }
}

extension Image {
    init(skeyIcon name: String, size: CGFloat = 18) {
        self.init(nsImage: SKeyIcon.image(name, size: size))
        self = renderingMode(.template)
    }
}

struct SKeyIconLabel: View {
    let title: String
    let icon: String

    init(_ title: String, icon: String) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(skeyIcon: icon)
        }
    }
}
