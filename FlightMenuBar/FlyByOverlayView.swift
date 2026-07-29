import SwiftUI
import AppKit

// The fly-by pass itself: a United jet crosses the screen towing a rippling
// banner. Position, opacity, and audio pan are all pure functions of elapsed
// time (see FlyByMotion) driven from a single `startTime`, so nothing here
// holds animation state — TimelineView just re-evaluates the same math on
// every frame.
struct FlyByOverlayView: View {
    let screenSize: CGSize
    let sizeScale: Double
    let crossingDuration: Double
    let bannerText: String
    let reduceMotion: Bool
    let startTime: Date

    // Banner width and font size are measured from the actual text once at
    // init (not recomputed every frame) so the banner hugs whatever the user
    // typed instead of a fixed multiple of the plane's length.
    private let bannerWidth: CGFloat
    private let bannerHeight: CGFloat
    private let bannerFontSize: CGFloat

    init(screenSize: CGSize, sizeScale: Double, crossingDuration: Double, bannerText: String, reduceMotion: Bool, startTime: Date) {
        self.screenSize = screenSize
        self.sizeScale = sizeScale
        self.crossingDuration = crossingDuration
        self.bannerText = bannerText
        self.reduceMotion = reduceMotion
        self.startTime = startTime

        let planeWidth  = screenSize.width * 0.22 * sizeScale
        let planeHeight = planeWidth * (224.0 / 726.0) // matches UnitedPlane asset aspect ratio
        let height      = max(34, planeHeight * 0.8)
        let fontSize    = height * 0.28 // one step down from the original 0.38
        let textPadding = 16.0 * sizeScale
        let measured    = Self.measuredTextWidth(bannerText, fontSize: fontSize)
        let minWidth    = planeWidth * 0.85
        let maxWidth    = screenSize.width * 0.65

        self.bannerHeight   = height
        self.bannerFontSize = fontSize
        self.bannerWidth    = min(max(measured + textPadding * 2, minWidth), maxWidth)
    }

    private static func measuredTextWidth(_ text: String, fontSize: CGFloat) -> CGFloat {
        let base = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) } ?? base
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    private var planeWidth: CGFloat { screenSize.width * 0.22 * sizeScale }
    private var planeHeight: CGFloat { planeWidth * (224.0 / 726.0) } // matches UnitedPlane asset aspect ratio
    private var towLineLength: CGFloat { planeWidth * 0.22 }
    private var verticalCenter: CGFloat { screenSize.height * 0.32 }
    private var bobAmplitude: CGFloat { 12 * sizeScale }
    private var swingLag: TimeInterval { 0.35 }

    var body: some View {
        Group {
            if reduceMotion {
                reducedMotionBody
            } else {
                TimelineView(.animation) { context in
                    crossingBody(elapsed: context.date.timeIntervalSince(startTime))
                }
            }
        }
        .frame(width: screenSize.width, height: screenSize.height)
        .allowsHitTesting(false)
    }

    // MARK: - Full crossing

    @ViewBuilder
    private func crossingBody(elapsed: TimeInterval) -> some View {
        let progress = FlyByMotion.progress(elapsed: elapsed, duration: crossingDuration)
        let opacity  = FlyByMotion.opacity(elapsed: elapsed, duration: crossingDuration)

        // Plane travels fully off-screen left to fully off-screen right.
        let planeX = -planeWidth + CGFloat(progress) * (screenSize.width + 2 * planeWidth)
        let planeBobNow = CGFloat(FlyByMotion.bob(elapsed: elapsed)) * bobAmplitude
        let planeY = verticalCenter + planeBobNow

        // Banner bob lags the plane's, which is what makes it look towed
        // rather than rigidly attached — the delta between "now" and
        // "lagged" also drives a small pendulum swing.
        let laggedElapsed = max(elapsed - swingLag, 0)
        let bannerBobLagged = CGFloat(FlyByMotion.bob(elapsed: laggedElapsed)) * bobAmplitude
        let bannerY = verticalCenter + bannerBobLagged + towLineLength * 0.25
        let swingDegrees = min(max((planeBobNow - bannerBobLagged) / max(bobAmplitude, 1) * 5, -8), 8)

        let planeTailX = planeX - planeWidth / 2
        let planeTailY = planeY - planeHeight * 0.02
        let bannerAttachX = planeTailX - towLineLength
        let bannerCenterX = bannerAttachX - bannerWidth / 2

        ZStack {
            towLine(from: CGPoint(x: planeTailX, y: planeTailY),
                    to: CGPoint(x: bannerAttachX, y: bannerY))

            waveBanner(elapsed: elapsed)
                .frame(width: bannerWidth, height: bannerHeight)
                .rotationEffect(.degrees(swingDegrees), anchor: .trailing)
                .position(x: bannerCenterX, y: bannerY)

            planeImage
                .frame(width: planeWidth, height: planeHeight)
                .position(x: planeX, y: planeY)
        }
        .opacity(opacity)
    }

    // MARK: - Reduced motion

    private var reducedMotionBody: some View {
        TimelineView(.animation) { context in
            let elapsed = context.date.timeIntervalSince(startTime)
            let opacity = FlyByMotion.opacity(elapsed: elapsed, duration: 6)
            VStack(spacing: 14) {
                planeImage.frame(width: planeWidth, height: planeHeight)
                flatBanner
                    .frame(width: bannerWidth, height: bannerHeight)
            }
            .position(x: screenSize.width / 2, y: screenSize.height / 2)
            .opacity(opacity)
        }
    }

    // MARK: - Pieces

    private var planeImage: some View {
        Image("UnitedPlane")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
    }

    private func towLine(from: CGPoint, to: CGPoint) -> some View {
        Path { path in
            path.move(to: from)
            let sag = max(towLineLength * 0.2, 4)
            let control = CGPoint(x: (from.x + to.x) / 2, y: max(from.y, to.y) + sag)
            path.addQuadCurve(to: to, control: control)
        }
        .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
        .shadow(color: .black.opacity(0.25), radius: 1)
    }

    // Ripples the banner without Metal: the fabric is sliced into narrow
    // vertical strips, each a clipped window onto the same full-size content,
    // offset vertically by a sine wave whose amplitude ramps up toward the
    // free (leading) edge — so the flapping tail whips hardest while the
    // edge nearest the plane stays comparatively still.
    private static let waveStripCount = 22
    private static let waveWavelength = 10.0
    private static let waveSpeed      = 3.2

    @ViewBuilder
    private func waveBanner(elapsed: TimeInterval) -> some View {
        let strips = Self.waveStripCount
        let stripWidth = bannerWidth / CGFloat(strips)
        let amplitude = 7.0 * sizeScale

        HStack(spacing: 0) {
            ForEach(0..<strips, id: \.self) { i in
                let xNorm = (Double(i) + 0.5) / Double(strips)
                let amp = amplitude * (1.0 - 0.85 * xNorm)
                let phase = xNorm * Self.waveWavelength - elapsed * Self.waveSpeed
                let dy = sin(phase) * amp

                bannerFabric
                    .frame(width: bannerWidth, height: bannerHeight)
                    .offset(x: -CGFloat(i) * stripWidth)
                    .frame(width: stripWidth, height: bannerHeight, alignment: .leading)
                    .clipped()
                    .offset(y: dy)
            }
        }
        .frame(width: bannerWidth, height: bannerHeight)
    }

    private var flatBanner: some View { bannerFabric }

    private var bannerFabric: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(LinearGradient(
                    colors: [Color(red: 0.05, green: 0.24, blue: 0.66), Color(red: 0.0, green: 0.13, blue: 0.42)],
                    startPoint: .top, endPoint: .bottom
                ))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(0.9), lineWidth: 1.5))
            Text(bannerText)
                .font(.system(size: bannerFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .padding(.horizontal, 6)
        }
    }
}
