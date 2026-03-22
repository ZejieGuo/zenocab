//
//  ContentView.swift
//  Zenocab
//
//  Created by Zejie Guo on 21.03.2026.
//

import SwiftUI
// Import our core logic and database
import ZenocabCore

struct ContentView: View {
    @State private var hasEnteredApp = false

    var body: some View {
        Group {
            if hasEnteredApp {
                DashboardView()
            } else {
                LandingView {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        hasEnteredApp = true
                    }
                }
            }
        }
    }
}

private struct LandingView: View {
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            ZenocabTheme.lavender
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 34)

                HStack {
                    Spacer()
                    BundleSVGView(resourceName: "zenocab_landing_page_illustration")
                        .frame(width: 360, height: 360)
                        .clipped()
                    Spacer()
                }

                Spacer(minLength: 32)

                VStack(spacing: 2) {
                    Text("Build your vocabulary,")
                    Text("one match at a time.")
                }
                .font(.system(size: 34, weight: .regular, design: .default))
                .foregroundColor(ZenocabTheme.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

                Button(action: onContinue) {
                    Text("Start Learning")
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(LandingPrimaryButtonStyle())
                .padding(.top, 44)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 26)
        }
    }
}

private struct LandingPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .default))
            .foregroundColor(ZenocabTheme.softWhite)
            .frame(minHeight: 56)
            .padding(.horizontal, 18)
            .background(configuration.isPressed ? ZenocabTheme.ink.opacity(0.9) : ZenocabTheme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
    }
}
