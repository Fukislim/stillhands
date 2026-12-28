import CoreImage
import Foundation
import ImageIO
import StillhandsCore

enum FaceTools {
    static func installModel(from argument: String?) -> Never {
        guard let source = argument.map({ $0.contains("://") ? URL(string: $0) : URL(fileURLWithPath: $0) }) ?? FaceModelStore.downloadURL else {
            fail("not a valid URL: \(argument ?? "")")
        }
        Task {
            do {
                try await FaceModelStore.install(from: source)
                print("installed \(FaceModelStore.installedURL.path)")
                exit(0)
            } catch {
                fail(error.localizedDescription)
            }
        }
        dispatchMain()
    }

    static func evaluate(lfw: String, pairsFile: String) -> Never {
        guard let engine = FaceEngine() else { fail("no face model installed, run --install-face-model first") }
        guard let text = try? String(contentsOfFile: pairsFile, encoding: .utf8) else { fail("can't read \(pairsFile)") }

        func path(_ name: Substring, _ number: Substring) -> String {
            "\(lfw)/\(name)/\(name)_\(String(format: "%04d", Int(number) ?? 0)).jpg"
        }
        let pairs: [(String, String, Bool)] = text.split(separator: "\n").dropFirst().compactMap { line in
            let f = line.split(whereSeparator: \.isWhitespace)
            switch f.count {
            case 3: return (path(f[0], f[1]), path(f[0], f[2]), true)
            case 4: return (path(f[0], f[1]), path(f[2], f[3]), false)
            default: return nil
            }
        }

        let started = Date()
        var readings: [String: FaceReading?] = [:]
        for file in Set(pairs.flatMap { [$0.0, $0.1] }) {
            let image = CGImageSourceCreateWithURL(URL(fileURLWithPath: file) as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
            readings[file] = image.flatMap(engine.inspect)
        }
        let found = readings.values.compactMap { $0 }
        let ms = Date().timeIntervalSince(started) * 1000 / Double(readings.count)
        print("images \(readings.count), face found \(percent(found.count, readings.count)), usable for unlock \(percent(found.filter(\.usable).count, readings.count)), \(String(format: "%.1f", ms)) ms per image")

        let scored = pairs.map { a, b, same -> (Float, Bool) in
            guard let x = readings[a] ?? nil, let y = readings[b] ?? nil else { return (-1, same) }
            return (FaceTemplate.cosine(x.embedding, y.embedding), same)
        }
        let genuine = scored.filter(\.1).map(\.0)
        let impostor = scored.filter { !$0.1 }.map(\.0)
        print("pairs: \(genuine.count) same person, \(impostor.count) different people")
        print("threshold  TAR      FAR")
        let thresholds = (20...60).map { Float($0) / 100 }
        for t in thresholds {
            print(String(format: "%.2f       %@  %@", t, percent(genuine.filter { $0 >= t }.count, genuine.count), percent(impostor.filter { $0 >= t }.count, impostor.count)))
        }
        if let base = thresholds.first(where: { t in impostor.filter { $0 >= t }.count * 1000 <= impostor.count }) {
            let shipped = base + 0.05
            print(String(format: "base threshold %.2f (FAR <= 0.1%%), shipped %.2f: TAR %@, FAR %@", base, shipped,
                         percent(genuine.filter { $0 >= shipped }.count, genuine.count), percent(impostor.filter { $0 >= shipped }.count, impostor.count)))
        }
        exit(0)
    }

    private struct BlinkPhase {
        let name: String
        let prompt: String
        let seconds: TimeInterval
    }

    private static let blinkPhases =
        [BlinkPhase(name: "still", prompt: "Look at the camera and do NOT blink", seconds: 10)]
        + (1...8).map { BlinkPhase(name: "set\($0)", prompt: "Set \($0) of 8: blink \(FaceAttempt.blinksNeeded) times quickly NOW", seconds: 4) }
        + [BlinkPhase(name: "natural", prompt: "Read something on screen, glance at the keyboard, blink normally", seconds: 15)]

    static func blinkTest(recording: String) -> Never {
        guard let engine = FaceEngine() else { fail("no face model installed, run --install-face-model first") }
        let feed = CameraFeed()
        CameraFeed.requestAccess { granted in
            guard granted else { fail("camera access denied") }
            var rows = ["phase,seconds,openness"]
            var phase = -1
            var phaseStart = Date.distantPast
            var detector = BlinkDetector()
            var blinks: [BlinkDetector.Blink] = []
            var unlocks = false
            var frames = 0
            _ = feed.subscribe { frame, time in
                if phase < 0 || time.timeIntervalSince(phaseStart) >= blinkPhases[phase].seconds {
                    if phase >= 0 {
                        print(String(format: "   counted %d blinks, %@, %.0f fps", blinks.count, unlocks ? "would unlock" : "stays locked", Double(frames) / blinkPhases[phase].seconds))
                    }
                    phase += 1
                    guard phase < blinkPhases.count else {
                        do { try rows.joined(separator: "\n").write(toFile: recording, atomically: true, encoding: .utf8) } catch { fail("can't write \(recording)") }
                        print("Saved \(rows.count - 1) frames to \(recording) (eye openness only, no images).")
                        exit(0)
                    }
                    (phaseStart, blinks, unlocks, frames) = (time, [], false, 0)
                    print("\u{07}\(blinkPhases[phase].prompt) (\(Int(blinkPhases[phase].seconds)) s)")
                }
                frames += 1
                let openness = engine.read(frame)?.openness
                if let openness, let blink = detector.add(openness, at: time).blink {
                    blinks.append(blink)
                    unlocks = unlocks || FaceAttempt.isGesture(blinks)
                }
                rows.append("\(blinkPhases[phase].name),\(String(format: "%.3f", time.timeIntervalSince(phaseStart))),\(openness.map { String(format: "%.4f", $0) } ?? "")")
            }
        }
        dispatchMain()
    }

    private static func percent(_ part: Int, _ whole: Int) -> String {
        String(format: "%6.2f%%", whole == 0 ? 0 : Double(part) * 100 / Double(whole))
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("error: \(message)\n".utf8))
        exit(1)
    }
}
