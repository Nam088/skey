import Foundation
import ImageIO
import Vision

enum ClipboardOCRService {
    enum RecognitionError: Error {
        case invalidImage
    }

    struct Line: Sendable {
        let text: String
        /// Normalized coordinates in the oriented image, with its origin at the bottom left.
        let bounds: CGRect
        let carets: [CGFloat]

        func text(in offsets: Range<Int>) -> String {
            let start = text.index(text.startIndex, offsetBy: offsets.lowerBound)
            let end = text.index(start, offsetBy: offsets.count)
            return String(text[start..<end])
        }
    }

    static func recognizeText(from imageData: Data) throws -> String {
        try recognizeLines(from: imageData, includesSelectionGeometry: false).map(\.text).joined(separator: "\n")
    }

    static func recognizeLines(from imageData: Data, includesSelectionGeometry: Bool = true) throws -> [Line] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw RecognitionError.invalidImage
        }

        let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let rawOrientation = (metadata?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value
        let orientation = rawOrientation.flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        if let supported = try? request.supportedRecognitionLanguages() {
            let preferred = ["vi-VN", "en-US"].compactMap { identifier in
                supported.first { $0.caseInsensitiveCompare(identifier) == .orderedSame }
                    ?? supported.first { $0.split(separator: "-").first == identifier.split(separator: "-").first }
            }
            if !preferred.isEmpty {
                request.recognitionLanguages = preferred
            }
        }

        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        try handler.perform([request])

        return (request.results ?? []).compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            let bounds = observation.boundingBox
            let carets = includesSelectionGeometry ? caretPositions(for: candidate, text: text, in: bounds) : []
            return Line(text: text, bounds: bounds, carets: carets)
        }
    }

    private static func caretPositions(for candidate: VNRecognizedText, text: String, in bounds: CGRect) -> [CGFloat] {
        let original = candidate.string
        guard let range = original.range(of: text, options: .literal) else {
            return (0...text.count).map { bounds.minX + bounds.width * CGFloat($0) / CGFloat(text.count) }
        }

        let boxes: [CGRect?] = original[range].indices.map { start in
            let end = original.index(after: start)
            guard let box = (try? candidate.boundingBox(for: start..<end))?.boundingBox,
                  box.width > 0, box.height > 0 else { return nil }
            return box
        }
        let first = boxes.first { $0 != nil } ?? nil
        let last = boxes.last { $0 != nil } ?? nil
        let direction: CGFloat = (first?.midX ?? 0) > (last?.midX ?? 0) ? -1 : 1

        func leading(_ box: CGRect) -> CGFloat { min(direction * box.minX, direction * box.maxX) }
        func trailing(_ box: CGRect) -> CGFloat { max(direction * box.minX, direction * box.maxX) }

        // Vision can report the same enclosing box for multiple characters.
        // Divide that box across its characters and fit spaces between their neighbors.
        var spans: [(start: CGFloat, end: CGFloat)] = []
        var start = 0
        while start < boxes.count {
            let box = boxes[start]
            var end = start + 1
            while end < boxes.count && boxes[end] == box { end += 1 }

            let lower = box.map(leading) ?? spans.last?.end ?? leading(bounds)
            let nextBox = end < boxes.count ? boxes[end] : nil
            let upper = box.map(trailing) ?? nextBox.map(leading) ?? trailing(bounds)
            let step = max(0, upper - lower) / CGFloat(end - start)
            for index in 0..<(end - start) {
                spans.append((lower + CGFloat(index) * step, lower + CGFloat(index + 1) * step))
            }
            start = end
        }

        guard let firstSpan = spans.first, let lastSpan = spans.last else { return [] }
        var positions = [firstSpan.start]
        for index in spans.indices.dropFirst() {
            let midpoint = (spans[index - 1].end + spans[index].start) / 2
            positions.append(max(positions[index - 1], midpoint))
        }
        positions.append(max(positions[positions.count - 1], lastSpan.end))
        return positions.map { $0 * direction }
    }
}
