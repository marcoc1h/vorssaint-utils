// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

private typealias Support = NotchPrometheeSupport

/// The closed island during a Promethee focus session: the app's logo and
/// the session's state left of the camera, its clock on the right.
struct NotchPrometheeStrip: View {
    @ObservedObject var service: NotchService
    /// Where the island draws it: its own strip as of the last update, or
    /// another display's when the island shows on every display.
    var displayGeometry: NotchGeometry? = nil
    @ObservedObject private var promethee = PrometheeSessionService.shared

    var body: some View {
        let reading = Support.Reading(promethee.state)
        // A session ending clears its clock before the strip has left.
        NotchStripHold(reading, shows: reading != nil) { held in
            if let held {
                NotchPrometheeActivity(service: service, reading: held) {
                    strip(held, geometry: displayGeometry ?? service.compactActivityGeometry)
                }
            }
        }
    }

    private func strip(_ reading: Support.Reading, geometry: NotchGeometry) -> some View {
        let height = geometry.compactActivityContentHeight
        let wing = geometry.compactActivityWingWidth
        return HStack(spacing: 0) {
            Group {
                if wing >= 28 { NotchPrometheeMark(paused: reading.paused, height: height) }
            }
            .padding(.leading, Support.leadingInset(in: geometry))
            .frame(width: wing, height: height, alignment: .leading)
            Color.clear.frame(width: geometry.compactActivityCameraGap)
            Group {
                if wing >= 42 {
                    NotchPrometheeClock(service: service, reading: reading,
                                        font: .system(size: Support.textSize(height: height), weight: .medium))
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(.trailing, Support.clockInset)
            .frame(width: wing, height: height, alignment: .trailing)
        }
        .frame(height: height)
        .padding(.horizontal, geometry.compactActivityHorizontalPadding)
        .padding(.top, geometry.compactActivityTopPadding)
    }
}

/// The same session in a floating capsule, in one row from end to end.
struct NotchCapsulePrometheeStrip: View {
    @ObservedObject var service: NotchService
    let size: CGSize
    /// Another display's capsule, when the island shows on every display.
    var displayGeometry: NotchGeometry? = nil
    @ObservedObject private var promethee = PrometheeSessionService.shared

    var body: some View {
        let reading = Support.Reading(promethee.state)
        NotchStripHold(reading, shows: reading != nil) { held in
            if let held {
                NotchPrometheeActivity(service: service, reading: held) {
                    NotchCapsuleRow(size: size, geometry: displayGeometry ?? service.geometry) {
                        HStack(spacing: NotchCapsuleLayout.spacing) {
                            NotchPrometheeMark(paused: held.paused, height: size.height)
                            NotchPrometheeClock(service: service, reading: held,
                                                font: Font(NotchCapsuleLayout.readingFont as CTFont))
                                .fixedSize()
                        }
                    }
                }
            }
        }
    }
}

/// One button that opens the island, fading in as the wings make room and
/// out before they fold.
private struct NotchPrometheeActivity<Content: View>: View {
    @ObservedObject var service: NotchService
    let reading: Support.Reading
    @ViewBuilder let content: () -> Content
    @ObservedObject private var l10n = L10n.shared
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let text = FeatureStrings.notchPromethee(l10n.language)
        let shown = arrived && !service.prometheeDeparting
        Button { service.openActivity(NotchCompactActivity.promethee.module) } label: {
            content().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .opacity(shown ? 1 : 0)
        .animation(service.prometheeDeparting ? .easeIn(duration: Support.departureFade(reduceMotion: reduceMotion))
            : .easeInOut(duration: Support.arrivalFade).delay(Support.arrivalDelay(reduceMotion: reduceMotion)), value: shown)
        .onAppear { arrived = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Promethee, " + (reading.paused ? text.paused : text.running))
        .accessibilityValue(Support.clockText(reading.elapsed))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { service.openActivity(NotchCompactActivity.promethee.module) }
        .accessibilityHint(FeatureStrings.notch(l10n.language).open)
        .accessibilityIdentifier("notch.promethee")
    }
}

/// Promethee's logo, then a green dot while the session runs or an orange
/// pause sign, crossfading in the same place.
private struct NotchPrometheeMark: View {
    let paused: Bool
    let height: CGFloat

    private static let logo: NSImage? = {
        guard let url = Bundle.main.url(forResource: "promethee-logo", withExtension: "png",
                                        subdirectory: "Images") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        let side = min(Support.logoSide, max(8, height - 8))
        HStack(spacing: Support.markSpacing) {
            if let logo = Self.logo {
                Image(nsImage: logo)
                    .renderingMode(.template)
                    .interpolation(.high)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: side, height: side)
            }
            ZStack(alignment: .leading) {
                Circle()
                    .fill(Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255))
                    .frame(width: Support.runningSide, height: Support.runningSide)
                    .opacity(paused ? 0 : 1)
                HStack(spacing: 2) {
                    ForEach(0..<2, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 1.25).frame(width: 2.5, height: Support.pausedSide)
                    }
                }
                .foregroundStyle(Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255))
                .frame(width: Support.pausedSide)
                .opacity(paused ? 1 : 0)
            }
            .animation(.easeInOut(duration: Support.stateFade), value: paused)
        }
    }
}

private struct NotchPrometheeClock: View {
    let service: NotchService
    let reading: Support.Reading
    let font: Font

    var body: some View {
        let text = Support.clockText(reading.elapsed)
        Text(text)
            .font(font)
            .monospacedDigit()
            .lineLimit(1)
            .opacity(reading.paused ? Support.pausedOpacity : 1)
            .animation(.easeInOut(duration: Support.stateFade), value: reading.paused)
            // A clock that gains a digit, like an hour passing, may need
            // wider wings; the service measures the same clock.
            .onChange(of: NotchAgentSupport.readingShape(text)) { _, _ in
                DispatchQueue.main.async { service.refreshPresentation() }
            }
    }
}
